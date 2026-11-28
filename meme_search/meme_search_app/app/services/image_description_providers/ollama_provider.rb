# frozen_string_literal: true

require "open3"

module ImageDescriptionProviders
  class OllamaProvider < OpenaiProvider
    MODEL = "qwen3.5:9b"
    OPTIONS = { temperature: 0, seed: 42, num_ctx: 4096, num_predict: 400 }.freeze
    FIELDS = %w[captions scene situation alias evidence].freeze

    def test_connection
      content = chat(TEST_PROMPT, TEST_IMAGE_DATA_URL.split(",", 2).last, options: OPTIONS.merge(num_predict: 16))
      if content.present?
        Result.new(success: true, message: "Ollama vision connection test passed. Model: #{model}", queued: false)
      else
        Result.new(success: false, message: "Ollama returned an empty response.", queued: false)
      end
    rescue StandardError => e
      Result.new(success: false, message: e.message, queued: false)
    end

    private

    def request_description(image_core)
      path = image_file(image_core)
      prompt = ENV["LLM_USER_PROMPT"].presence ||
        "#{File.read(Rails.root.join('config/llm_prompts/qwen_vision.txt')).strip}\nOCR hint: #{ocr_lines(path).to_json}"
      chat(prompt, Base64.strict_encode64(File.binread(path)))
    end

    def chat(prompt, image, options: OPTIONS)
      uri = URI.join(base_url, "/api/chat")
      http = Net::HTTP.new(uri.host, uri.port, nil)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 180
      request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
      request["Authorization"] = "Bearer #{api_key}" if api_key.present?
      request.body = {
        model: model, stream: false, think: false, keep_alive: "2m", options: options,
        messages: [{ role: "user", content: prompt, images: [image] }]
      }.to_json
      response = http.request(request)
      raise "Ollama vision API error: #{response.code} #{response.message}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body).dig("message", "content").to_s
    end

    def normalize_description(content)
      json = content.strip
      blocks = json.scan(/```(?:json)?\s*(\{.*?\})\s*```/mi)
      json = blocks.first.first if blocks.one?
      record = JSON.parse(json)
      return unless record.is_a?(Hash) && FIELDS.all? { |key| record.key?(key) }

      captions = record.fetch("captions")
      return unless captions.is_a?(Array) && captions.all?(String)

      scene = record.fetch("scene")
      if scene.is_a?(Hash) && (scene.keys - %w[objects actions panels]).empty? &&
          scene.values.all? { |group| group.is_a?(Array) && group.all?(String) }
        scene = scene.values.flatten.join(", ")
      end
      return unless scene.is_a?(String)

      evidence = record["evidence"]
      name = record["alias"] if evidence.is_a?(String) && evidence.present?
      fields = captions + [scene, record["situation"], name]
      super(fields.grep(String).map(&:strip).reject(&:empty?).join(", "))
    rescue JSON::ParserError
      nil
    end

    def ocr_lines(path)
      require "vips"

      image = Vips::Image.new_from_file(path.to_s).autorot.colourspace("b-w")[0]
      low, high = image.min, image.max
      image = (image - low) * (255.0 / (high - low)) if high > low
      scale = [2.0, 1800.0 / [image.width, image.height].max].min
      image = image.resize(scale, kernel: "lanczos3") if scale > 1
      result, _, status = Open3.capture3({ "OMP_THREAD_LIMIT" => "1" }, "tesseract", "stdin", "stdout",
        "-l", "rus+eng", "--oem", "1", "--psm", "11", "tsv",
        stdin_data: image.cast("uchar").write_to_buffer(".png"), binmode: true)
      return [] unless status.success?

      words = result.force_encoding("UTF-8").scrub.lines.filter_map do |line|
        fields = line.chomp.split("\t", 12)
        [fields[1, 4], fields.last] if fields.length == 12 && fields.first == "5" && fields.last.present?
      end
      words.group_by(&:first).values.first(32).map { |line| line.map(&:last).join(" ").first(300) }
    rescue LoadError, Errno::ENOENT, Vips::Error => e
      Rails.logger.warn("Ollama OCR hint unavailable: #{e.message}")
      []
    end
  end
end
