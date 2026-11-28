# frozen_string_literal: true

require "test_helper"

class ImageDescriptionProviders::OllamaProviderTest < ActiveSupport::TestCase
  test "the configured native adapter is used for Qwen" do
    previous = ENV["OLLAMA_NATIVE_VISION"]
    ENV["OLLAMA_NATIVE_VISION"] = "1"
    assert_instance_of ImageDescriptionProviders::OllamaProvider, ImageDescriptionProviders::Factory.build(configuration)
  ensure
    ENV["OLLAMA_NATIVE_VISION"] = previous
  end

  test "uses tested Qwen settings and converts a fenced response into searchable plain text" do
    provider = ImageDescriptionProviders::OllamaProvider.new(configuration)
    response = {
      "captions" => ["ШЛЮХА!"], "scene" => { "objects" => ["Медведь"] },
      "situation" => "Ругается.", "alias" => "Unsupported name", "evidence" => []
    }
    request = stub_request(:post, "http://ollama.test/api/chat").with(body: hash_including(
      "model" => "qwen3.5:9b", "think" => false, "stream" => false, "keep_alive" => "2m",
      "options" => { "temperature" => 0, "seed" => 42, "num_ctx" => 4096, "num_predict" => 400 }
    )).to_return(body: { message: { content: "```json\n#{response.to_json}\n```" } }.to_json)

    description = provider.send(:normalize_description, provider.send(:chat, "prompt", "image-data"))

    assert_equal "ШЛЮХА!, Медведь, Ругается.", description
    assert_requested request
  end

  private

  def configuration
    ImageDescriptionProviders::Configuration.from_job_options({
      "provider" => "openai", "openai_base_url" => "http://ollama.test/v1", "openai_model" => "qwen3.5:9b"
    })
  end
end
