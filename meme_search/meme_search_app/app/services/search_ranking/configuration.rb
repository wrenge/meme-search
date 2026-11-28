# frozen_string_literal: true

require "digest"
require "json"

module SearchRanking
  class Configuration
    DEFAULT_EMBEDDING_MODEL = "sentence-transformers/all-MiniLM-L6-v2"
    LABSE = "sentence-transformers/LaBSE"
    SIGLIP = "google/siglip2-base-patch16-224"
    MLATEON = "litert-community/mLateOn"
    INFERENCE_INPUTS = { SIGLIP => "picture", MLATEON => "description" }.freeze
    INFERENCE_DIMENSIONS = { SIGLIP => 768, MLATEON => 128 }.freeze
    TEXT_INPUTS = %w[description comma_tokens].freeze
    SNIPPET_STORAGE = "image_embeddings"
    DOCUMENT_STORAGE = "search_ranking_documents"

    Vector = Data.define(:name, :dimensions, :storage) do
      def existing_snippets?
        storage == SNIPPET_STORAGE
      end
    end

    Channel = Data.define(:model, :input, :revision, :vector) do
      def lexical?
        model == "bm25"
      end

      def inference?
        INFERENCE_INPUTS.key?(model)
      end

      def local_embedding?
        !lexical? && !inference?
      end

      def snippets?
        vector&.existing_snippets?
      end

      def key
        identity = [model, input, revision]
        identity << [vector.name, vector.dimensions] if vector&.name
        Digest::SHA256.hexdigest(identity.to_json)
      end

      def inputs(description)
        case input
        when "description" then [description.to_s.strip.presence].compact
        when "comma_tokens" then description.to_s.split(",").map(&:strip).reject(&:empty?).uniq
        end
      end
    end

    attr_reader :channels, :depth, :reranker, :rerank_depth, :inference_url, :embedding_model,
      :local_dimensions, :snippet_vector

    def self.current
      path = ENV["MEME_SEARCH_RANKING_CONFIG"]
      new(path.present? ? JSON.parse(File.read(path)) : {})
    rescue JSON::ParserError, SystemCallError => e
      raise ArgumentError, "Cannot read MEME_SEARCH_RANKING_CONFIG: #{e.message}"
    end

    def initialize(settings)
      @inference_url = settings["inference_url"]
      @vectors = build_vectors(settings.fetch("vectors")) if settings.key?("vectors")
      hybrid = settings.fetch("hybrid", {})
      reranking = settings.fetch("reranking", {})
      @depth = depth_for(hybrid)
      @rerank_depth = depth_for(reranking)
      configured = hybrid.fetch("channels") { [{ "model" => legacy_embedding_model, "input" => "snippets" }] }
      unless configured.is_a?(Array) && configured.any?
        raise ArgumentError, "Ranking channels must be a nonempty array"
      end
      configured = configured.map { |channel| build_channel(channel, reranking: false) }.uniq
      local_channels = configured.select(&:local_embedding?)
      local_models = local_channels.map(&:model).uniq
      raise ArgumentError, "Ranking supports one in-process embedding model" if local_models.many?

      @embedding_model = local_models.first
      dimensions = local_channels.filter_map { |channel| channel.vector.dimensions }.uniq
      raise ArgumentError, "One embedding model must use the same vector dimensions" if dimensions.many?

      @local_dimensions = dimensions.first
      @snippet_vector = local_channels.find(&:snippets?)&.vector
      @channels = enabled?(hybrid) ? configured : configured.first(1)
      rerank_enabled = enabled?(reranking)
      configured_reranker = build_channel(reranking, reranking: true) if rerank_enabled || (@vectors && reranking.key?("model"))
      @reranker = configured_reranker if rerank_enabled
      validate_vector_bindings(configured + [configured_reranker].compact)
      if indexed_channels.any?(&:inference?) && !inference_url.to_s.match?(%r{\Ahttps?://[^/]+})
        raise ArgumentError, "inference_url is required for channels using the inference service"
      end
    end

    def hybrid?
      channels.many?
    end

    def indexed_channels
      channels.reject { |channel| channel.lexical? || channel.snippets? } + [reranker].compact
    end

    private

    def legacy_embedding_model
      ENV.fetch("EMBEDDING_MODEL", DEFAULT_EMBEDDING_MODEL)
    end

    def enabled?(section)
      case section.fetch("enabled", false)
      when true then true
      when false then false
      else raise ArgumentError, "Ranking enabled must be a JSON boolean"
      end
    end

    def depth_for(section)
      depth = section.fetch("depth", 10)
      return depth if depth.is_a?(Integer) && depth.positive?

      raise ArgumentError, "Ranking depth must be a positive integer"
    end

    def build_vectors(settings)
      raise ArgumentError, "Ranking vectors must be a JSON object" unless settings.is_a?(Hash)

      settings.to_h do |name, definition|
        properties = definition.is_a?(Hash) ? definition : {}
        dimensions = properties["dimensions"]
        storage = properties.fetch("storage", DOCUMENT_STORAGE)
        unless name.match?(/\A[a-zA-Z0-9_-]+\z/) && dimensions.is_a?(Integer) && dimensions.positive? &&
            [SNIPPET_STORAGE, DOCUMENT_STORAGE].include?(storage)
          raise ArgumentError, "Invalid vector definition: #{name}"
        end

        [name, Vector.new(name:, dimensions:, storage:)]
      end
    end

    def validate_vector_bindings(channels)
      vector_channels = channels.reject(&:lexical?)
      if vector_channels.select(&:snippets?).map(&:vector).uniq.many?
        raise ArgumentError, "Only one vector can use #{SNIPPET_STORAGE}"
      end
      vector_channels.select { |channel| channel.vector.name }.group_by(&:vector).each do |vector, bindings|
        if bindings.uniq.many?
          raise ArgumentError, "Vector #{vector.name} must use a single model, input, and revision"
        end
      end
    end

    def vector_for(settings, model, input)
      if model == "bm25"
        raise ArgumentError, "BM25 does not use a vector" if settings.key?("vector")

        return
      end

      storage = input == "snippets" ? SNIPPET_STORAGE : DOCUMENT_STORAGE
      dimensions = INFERENCE_DIMENSIONS[model]
      if !@vectors && !settings.key?("vector")
        return Vector.new(name: nil, dimensions:, storage:)
      end

      name = settings["vector"]
      vector = @vectors&.fetch(name, nil)
      raise ArgumentError, "#{model} requires a defined vector (received #{name.inspect})" unless vector
      raise ArgumentError, "#{model} / #{input} requires #{storage} storage" unless vector.storage == storage
      if dimensions && vector.dimensions != dimensions
        raise ArgumentError, "#{model} requires #{dimensions} dimensions for vector #{name}"
      end

      vector
    end

    def build_channel(settings, reranking:)
      model = settings.fetch("model")
      model = LABSE if model == "labse"
      input = settings.fetch("input")
      inputs = case model
      when "bm25" then TEXT_INPUTS
      when SIGLIP, MLATEON then [INFERENCE_INPUTS.fetch(model)]
      when LABSE, DEFAULT_EMBEDDING_MODEL, legacy_embedding_model then TEXT_INPUTS + ["snippets"]
      else []
      end
      if !inputs.include?(input) || (model == MLATEON) != reranking
        raise ArgumentError, "Unsupported ranking model and input: #{model} / #{input}"
      end

      revision = if INFERENCE_INPUTS.key?(model)
        settings.fetch("revision").tap do |value|
          raise ArgumentError, "#{model} needs a pinned model revision" unless value.to_s.match?(/\A[0-9a-f]{40}\z/)
        end
      end
      Channel.new(model:, input:, revision:, vector: vector_for(settings, model, input))
    end
  end
end
