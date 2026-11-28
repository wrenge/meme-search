# frozen_string_literal: true

module SearchRanking
  class Engine
    RRF_K = 60

    def initialize(configuration = Configuration.current)
      @configuration = configuration
      @inference = Inference.new(configuration.inference_url)
    end

    def call(query, limit:, scope:)
      eligible_ids = scope.unscope(:order).reselect(:id)
      if @configuration.hybrid?
        ids = hybrid(query, scope, eligible_ids)
      else
        depth = @configuration.reranker ? [limit, @configuration.rerank_depth].max : limit
        ids = single_channel(query, scope, eligible_ids, depth)
      end
      ids = rerank(query, ids, eligible_ids) if @configuration.reranker && ids.length > 1
      ids = ids.first(limit)
      records = scope.where(id: ids).index_by(&:id)
      ids.filter_map { |id| records[id] }
    end

    private

    def single_channel(query, scope, eligible_ids, depth)
      channel = @configuration.channels.first
      return Lexical.new.rank(query, descriptions(scope), channel).first(depth) if channel.lexical?

      relation = vector_documents(channel, eligible_ids)
      return [] unless relation.exists?

      vector = channel.inference? ? infer_query(channel, query) : ImageEmbedding.embed_text(query)
      vector ? nearest(relation, vector, depth) : []
    end

    def hybrid(query, scope, eligible_ids)
      depth = @configuration.depth
      channels = @configuration.channels.filter_map do |channel|
        documents = vector_documents(channel, eligible_ids) unless channel.lexical?
        [channel, documents] if channel.lexical? || documents.exists?
      end

      # Keep database work on the caller's connection. Model inference and BM25
      # scoring can overlap without consuming extra Rails pool connections.
      if channels.any? { |channel, _| channel.local_embedding? }
        local_vector = Concurrent::Promises.future { ImageEmbedding.embed_text(query) }
      end
      if channels.any? { |channel, _| channel.lexical? }
        corpus = descriptions(scope)
        scorer = Lexical.new
      end
      tasks = channels.map do |channel, relation|
        task = if channel.lexical?
          Concurrent::Promises.future { scorer.rank(query, corpus, channel).first(depth) }
        elsif channel.inference?
          Concurrent::Promises.future { infer_query(channel, query) }
        else
          local_vector
        end
        [channel, relation, task]
      end

      rankings = tasks.filter_map do |channel, relation, task|
        result = task.value!
        next unless result

        channel.lexical? ? result : nearest(relation, result, depth)
      end
      fuse(rankings)
    end

    def descriptions(scope)
      scope.unscope(:order).pluck(:id, :description)
    end

    def infer_query(channel, query)
      optional(channel) { @inference.embed(channel, text: query) }
    end

    def vector_documents(channel, eligible_ids)
      relation = if channel.snippets?
        ImageEmbedding.where(image_core_id: eligible_ids)
      else
        current_documents(channel, eligible_ids)
      end
      relation.where.not(embedding: nil)
    end

    def nearest(relation, vector, depth)
      table = relation.klass.quoted_table_name
      # The vector is serialized and quoted by PostgreSQL's adapter before SQL assembly.
      value = relation.klass.with_connection { |connection| connection.quote(vector.map { |item| Float(item) }.to_json) }
      distance = Arel.sql("MIN(#{table}.embedding <=> #{value}::vector)")
      id = Arel.sql("#{table}.image_core_id")
      relation.group(id).order(distance, id).limit(depth).pluck(id)
    end

    def current_documents(channel, eligible_ids)
      documents = SearchRankingDocument.where(channel_key: channel.key, image_core_id: eligible_ids)
      return documents if channel.input == "picture"

      documents.joins(:image_core).where("search_ranking_documents.source_description = image_cores.description")
    end

    def fuse(rankings)
      scores = Hash.new(0.0)
      rankings.each do |ranking|
        ranking.each_with_index { |id, index| scores[id] += 1.0 / (RRF_K + index + 1) }
      end
      scores.keys.sort_by { |id| [-scores[id], id] }
    end

    def rerank(query, ids, eligible_ids)
      channel = @configuration.reranker
      window = ids.first(@configuration.rerank_depth)
      documents = current_documents(channel, eligible_ids).where(image_core_id: window).pluck(:image_core_id, :token_vectors).to_h
      candidates = window.select { |id| documents[id].present? }
      return ids if candidates.length < 2

      scores = optional(channel) { @inference.score(channel, query, documents.values_at(*candidates)) }
      return ids unless scores

      sorted = scores.each_index.sort_by { |index| [-scores[index], index] }.map { |index| candidates[index] }
      indexed = candidates.to_set
      window.map { |id| indexed.include?(id) ? sorted.shift : id } + ids.drop(window.length)
    end

    def optional(channel)
      yield
    rescue Inference::Error => e
      Rails.logger.warn("Search ranking #{channel.model} unavailable: #{e.message}")
      nil
    end
  end
end
