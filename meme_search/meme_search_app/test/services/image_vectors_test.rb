require "test_helper"
require "digest"

class ImageVectorsTest < ActiveSupport::TestCase
  setup do
    configuration = SearchRanking::Configuration.new(
      "hybrid" => {
        "enabled" => true,
        "channels" => [
          { "model" => "bm25", "input" => "description" },
          { "model" => SearchRanking::Configuration::DEFAULT_EMBEDDING_MODEL, "input" => "description" }
        ]
      }
    )
    @channel = configuration.indexed_channels.sole
    @vectors = ImageVectors.new(configuration)
    @meme = image_cores(:one)
  end

  test "reports missing, indexed and outdated ranking vectors" do
    assert_includes statuses, :missing
    assert_includes @vectors.missing(ImageCore.all), @meme

    SearchRankingDocument.create!(image_core: @meme, channel_key: @channel.key, input: "description",
      fingerprint: Digest::SHA256.hexdigest(@meme.description))
    assert_equal :indexed, ranking_entry.status
    assert_equal 1, ranking_entry.count

    @meme.update_columns(description: "changed")
    assert_equal :outdated, ranking_entry.status
  end

  test "memes without a description do not need description vectors" do
    @meme.update_columns(description: "")

    assert_equal :no_description, ranking_entry.status
    assert_not_includes @vectors.missing(ImageCore.all), @meme
  end

  private

  def statuses
    @vectors.entries(@meme).map(&:status)
  end

  def ranking_entry
    @vectors.entries(@meme).last
  end
end
