# frozen_string_literal: true

require "test_helper"

class SearchRankingTest < ActiveSupport::TestCase
  URL = "http://search-inference.test"
  LABSE = { "model" => SearchRanking::Configuration::LABSE, "input" => "snippets", "vector" => "labse_snippets" }.freeze
  BM25 = { "model" => "bm25", "input" => "comma_tokens" }.freeze
  SIGLIP = {
    "model" => SearchRanking::Configuration::SIGLIP, "input" => "picture", "vector" => "siglip_pictures",
    "revision" => "75de2d55ec2d0b4efc50b3e9ad70dba96a7b2fa2"
  }.freeze
  MLATEON = {
    "enabled" => true, "model" => SearchRanking::Configuration::MLATEON, "input" => "description", "vector" => "mlateon_tokens",
    "revision" => "835d68d175edefe5bcf80357a854c6e0f4d114b7"
  }.freeze

  test "distinct search groups snippets before limiting and respects the image scope" do
    ImageEmbedding.delete_all
    first = image("first")
    second = image("second")
    third = image("third")
    [first, first, second, third].each { |record| add_embedding(record, vector(0)) }

    ImageEmbedding.stub(:embed_text, vector(0)) do
      assert_equal [first.id, second.id], MemeSearchQuery.vector("query", limit: 2).map(&:id)
      assert_equal [second.id, third.id], MemeSearchQuery.vector("query", limit: 2, scope: ImageCore.where(id: [second, third])).map(&:id)
    end
  end

  test "hybrid fuses scoped results, uses per-channel depth and falls back if inference fails" do
    semantic = image("semantic", "something else")
    caption = image("caption", "Ёжик, текст")
    picture = image("picture", "photo")
    hidden = image("hidden", "ёжик")
    add_embedding(semantic, vector(0))
    add_embedding(hidden, vector(0))
    hybrid = { "enabled" => true, "depth" => 1, "channels" => [LABSE, BM25, SIGLIP] }
    config = configuration("hybrid" => hybrid)
    [picture, hidden].each do |record|
      add_document(record, config.channels.last, embedding: vector(0, 768))
    end
    endpoint = stub_request(:post, "#{URL}/embedding").with(body: hash_including("text" => "ежик"))
      .to_return(body: { embedding: vector(0, 768) }.to_json)
    scope = ImageCore.where(id: [semantic, caption, picture])

    ImageEmbedding.stub(:embed_text, vector(0)) do
      engine = SearchRanking::Engine.new(config)
      assert_equal [semantic.id, caption.id, picture.id], engine.call("ежик", limit: 10, scope: scope).map(&:id)
      endpoint.to_return(status: 503)
      assert_equal [semantic.id, caption.id], engine.call("ежик", limit: 10, scope: scope).map(&:id)
    end
  end

  test "hybrid works with only the configured LaBSE snippets and BM25 channels" do
    semantic = image("semantic", "something else")
    caption = image("caption", "ёжик")
    add_embedding(semantic, vector(0))
    config = configuration("hybrid" => { "enabled" => true, "channels" => [LABSE, BM25] })

    assert_equal SearchRanking::Configuration::LABSE, config.embedding_model
    assert_equal "labse_snippets", config.snippet_vector.name
    assert_equal 768, config.local_dimensions
    assert_empty config.indexed_channels
    ImageEmbedding.stub(:embed_text, vector(0)) do
      result = SearchRanking::Engine.new(config).call("ежик", limit: 5, scope: ImageCore.where(id: [semantic, caption]))
      assert_equal [semantic.id, caption.id], result.map(&:id)
    end
  end

  test "turning hybrid off searches only the first configured channel" do
    semantic = image("semantic", "something else")
    caption = image("caption", "ёжик")
    add_embedding(semantic, vector(0))
    config = configuration("hybrid" => { "enabled" => false, "channels" => [BM25, LABSE, SIGLIP] })

    assert_equal ["bm25"], config.channels.map(&:model)
    assert_empty config.indexed_channels
    result = SearchRanking::Engine.new(config).call("ежик", limit: 5, scope: ImageCore.where(id: [semantic, caption]))
    assert_equal [caption.id], result.map(&:id)
  end

  test "vector channels require a defined name with the right dimensions and storage" do
    [
      [LABSE, "unknown", /requires a defined vector/],
      [LABSE, "siglip_pictures", /requires image_embeddings storage/],
      [SIGLIP, "mlateon_tokens", /requires 768 dimensions/],
      [BM25, "siglip_pictures", /BM25 does not use a vector/]
    ].each do |channel, name, message|
      error = assert_raises(ArgumentError) do
        configuration("hybrid" => { "channels" => [channel.merge("vector" => name)] })
      end
      assert_match(message, error.message)
    end
  end

  test "named snippet storage keeps populated vectors when dimensions differ" do
    meme = image("existing")
    record = add_embedding(meme, vector(0))

    SearchRanking::SnippetIndex.prepare!(dimensions: $embedding_dimensions, vector_name: "labse_snippets")
    error = assert_raises(ArgumentError) do
      SearchRanking::SnippetIndex.prepare!(dimensions: $embedding_dimensions + 1, vector_name: "labse_snippets")
    end
    assert_match(/image_embeddings contains #{$embedding_dimensions}-dimensional vectors/, error.message)
    assert_equal vector(0), record.reload.embedding
  end

  test "one channel uses the result limit even when hybrid is enabled" do
    first = image("first", "ёжик")
    second = image("second", "ёжик")
    config = SearchRanking::Configuration.new("hybrid" => { "enabled" => true, "depth" => 1, "channels" => [BM25] })

    assert_not config.hybrid?
    result = SearchRanking::Engine.new(config).call("ежик", limit: 2, scope: ImageCore.where(id: [first, second]))
    assert_equal [first.id, second.id], result.map(&:id)
  end

  test "a standalone SigLIP channel still indexes and searches through inference" do
    picture = image("picture", "photo")
    config = configuration("hybrid" => { "enabled" => false, "channels" => [SIGLIP, LABSE] })
    add_document(picture, config.channels.first, embedding: vector(0, 768))
    request = stub_request(:post, "#{URL}/embedding").with(body: hash_including("text" => "photo"))
      .to_return(body: { embedding: vector(0, 768) }.to_json)

    assert_equal config.channels, config.indexed_channels
    result = SearchRanking::Engine.new(config).call("photo", limit: 5, scope: ImageCore.where(id: picture))
    assert_equal [picture.id], result.map(&:id)
    assert_requested request
  end

  test "reranking touches only the configured window and ignores stale text vectors" do
    images = 4.times.map { |index| image("rank-#{index}", "description #{index}") }
    images.each { |record| add_embedding(record, vector(0)) }
    config = configuration("reranking" => MLATEON.merge("depth" => 3))
    images.each_with_index do |record, index|
      add_document(record, config.reranker, token_vectors: (index + 1).chr * 512)
    end
    images[1].update!(description: "a changed description")
    stub = stub_request(:post, "#{URL}/rerank").with(body: hash_including(
      "text" => "query", "documents" => [1, 3].map { |index| Base64.strict_encode64(index.chr * 512) }
    )).to_return(body: { scores: [1, 9] }.to_json)

    ImageEmbedding.stub(:embed_text, vector(0)) do
      result = SearchRanking::Engine.new(config).call("query", limit: 4, scope: ImageCore.where(id: images))
      assert_equal images.values_at(2, 1, 0, 3).map(&:id), result.map(&:id)
    end
    assert_requested stub
  end

  test "indexing retries safely and refreshes descriptions without rebuilding picture vectors" do
    config = configuration("reranking" => MLATEON, "hybrid" => { "enabled" => true, "channels" => [SIGLIP] })
    Dir.mktmpdir do |root|
      record = image("picture.png", "first description")
      path = Pathname.new(root).join(record.image_path.name)
      FileUtils.mkdir_p(path)
      File.binwrite(path.join(record.name), "fixture")
      embedding = stub_request(:post, "#{URL}/embedding").with(body: hash_including("image" => Base64.strict_encode64("fixture")))
        .to_return(body: { embedding: vector(0, 768) }.to_json)
      tokens = stub_request(:post, "#{URL}/document").to_return(
        { status: 503 }, { body: { tokens: Base64.strict_encode64("a" * 512) }.to_json }
      )

      MultiUserMode.stub(:media_root, Pathname.new(root)) do
        indexer = SearchRanking::Indexer.new(config)
        assert_raises(SearchRanking::Inference::Error) { indexer.call(record) }
        indexer.call(record)
        indexer.call(record)
        record.update!(description: "edited description")
        indexer.call(record)
        assert_equal 2, SearchRankingDocument.where(image_core: record).count
        assert_equal "edited description", SearchRankingDocument.find_by!(image_core: record, input: "description").source_description
        record.update!(name: "renamed.png")
        assert_not SearchRankingDocument.exists?(image_core: record, input: "picture")
      end

      assert_requested embedding, times: 1
      assert_requested tokens, times: 3
    end
  end

  private

  def configuration(options)
    vectors = {
      "labse_snippets" => { "dimensions" => 768, "storage" => "image_embeddings" },
      "siglip_pictures" => { "dimensions" => 768 },
      "mlateon_tokens" => { "dimensions" => 128 }
    }
    defaults = { "inference_url" => URL, "vectors" => vectors, "hybrid" => { "channels" => [LABSE] } }
    SearchRanking::Configuration.new(defaults.merge(options))
  end

  def image(name, description = "")
    ImageCore.create!(name: name, description: description, image_path: ImagePath.first)
  end

  def vector(axis, dimension = $embedding_dimensions)
    Array.new(dimension, 0.0).tap { |values| values[axis] = 1.0 }
  end

  def add_embedding(image, value)
    ImageEmbedding.create!(image_core: image, snippet: "snippet", embedding: value)
  end

  def add_document(image, channel, **attributes)
    SearchRankingDocument.create!(image_core: image, channel_key: channel.key, fingerprint: "test",
      input: channel.input, source_description: image.description, **attributes)
  end
end
