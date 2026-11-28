# frozen_string_literal: true

require "digest"

# Which search vectors a meme has, and how to refresh or backfill them.
#
# Two stores hold vectors:
# - image_embeddings: description snippets for the in-process embedding model (when the snippet index is on);
# - search_ranking_documents: one entry set per indexed ranking channel (pictures, descriptions, tokens).
class ImageVectors
  Entry = Data.define(:label, :model, :status, :count)

  def initialize(configuration = SearchRanking::Configuration.current)
    @configuration = configuration
    @channels = configuration.indexed_channels
  end

  def any?
    snippets? || @channels.any?
  end

  # Labels of the configured vector kinds, for the jobs page.
  def labels
    labels = []
    labels << "Description snippets (#{@configuration.embedding_model})" if snippets?
    labels + @channels.map { |channel| channel_label(channel) }
  end

  # One entry per configured vector kind with its state for this meme.
  def entries(image)
    entries = []
    if snippets?
      count = image.image_embeddings.count
      entries << Entry.new(label: "Description snippets", model: @configuration.embedding_model,
        status: count.positive? ? :indexed : missing_status(image, "description"), count: count)
    end
    documents = SearchRankingDocument.where(image_core_id: image.id).group_by(&:channel_key)
    @channels.each do |channel|
      rows = documents.fetch(channel.key, [])
      status =
        if rows.empty? then missing_status(image, channel.input)
        elsif channel.input != "picture" && rows.first.fingerprint != Digest::SHA256.hexdigest(image.description.to_s) then :outdated
        else :indexed
        end
      entries << Entry.new(label: channel_label(channel), model: channel.model, status: status, count: rows.size)
    end
    entries
  end

  # Memes in scope that lack a vector they could have.
  def missing(scope)
    described = ImageCore.where.not(description: [ nil, "" ])
    conditions = []
    conditions << described.where.not(id: ImageEmbedding.select(:image_core_id)) if snippets?
    @channels.each do |channel|
      base = channel.input == "picture" ? ImageCore.all : described
      conditions << base.where.not(id: SearchRankingDocument.where(channel_key: channel.key).select(:image_core_id))
    end
    return scope.none if conditions.empty?

    scope.where(id: conditions.reduce(:or).select(:id))
  end

  # force: rebuild vectors that already exist.
  def refresh(image, force: false)
    image.refresh_description_embeddings if snippets? && (force || !image.image_embeddings.exists?)
    SearchRanking::Indexer.new(@configuration).call(image, force: force) if @channels.any?
  end

  private

  def snippets?
    ImageEmbedding.snippet_index_enabled?
  end

  def missing_status(image, input)
    input != "picture" && image.description.blank? ? :no_description : :missing
  end

  def channel_label(channel)
    input = channel.input.humanize
    channel.vector&.name ? "#{input} (#{channel.vector.name})" : input
  end
end
