# frozen_string_literal: true

module ImageDescriptionProviders
  class Factory
    def self.build(configuration = Configuration.current)
      case configuration.provider.to_s.downcase
      when "local", ""
        LocalProvider.new
      when "openai"
        openai(configuration)
      else
        raise ArgumentError, "Unknown image description provider: #{configuration.provider}"
      end
    end

    def self.openai(configuration = Configuration.current)
      if ENV["OLLAMA_NATIVE_VISION"] == "1" && configuration.openai_model == OllamaProvider::MODEL
        OllamaProvider.new(configuration)
      else
        OpenaiProvider.new(configuration)
      end
    end
  end
end
