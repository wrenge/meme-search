# frozen_string_literal: true

require "base64"
require "json"
require "net/http"

module SearchRanking
  class Inference
    class Error < StandardError; end
    MAX_DOCUMENT_TOKENS = 512

    def initialize(url)
      @url = url
    end

    def embed(channel, text: nil, picture: nil)
      input = picture ? { image: Base64.strict_encode64(File.binread(picture)) } : { text: text }
      vector = post("embedding", channel, input)["embedding"]
      unless vector.is_a?(Array) && vector.length == channel.vector.dimensions &&
          vector.all? { |value| value.is_a?(Numeric) && value.finite? }
        raise Error, "Invalid embedding from inference service"
      end
      vector
    rescue SystemCallError => e
      raise Error, e.message
    end

    def tokens(channel, text)
      tokens = post("document", channel, { text: text })["tokens"]
      raise Error, "Invalid mLateOn token vectors" unless tokens.is_a?(String)

      bytes = Base64.strict_decode64(tokens)
      token_size = channel.vector.dimensions * 4 # float32
      unless bytes.bytesize.positive? && (bytes.bytesize % token_size).zero? && bytes.bytesize <= token_size * MAX_DOCUMENT_TOKENS
        raise Error, "Invalid mLateOn token vectors"
      end

      bytes
    rescue ArgumentError => e
      raise Error, e.message
    end

    def score(channel, text, documents)
      scores = post("rerank", channel, { text: text, documents: documents.map { |document| Base64.strict_encode64(document) } })["scores"]
      unless scores.is_a?(Array) && scores.length == documents.length && scores.all? { |value| value.is_a?(Numeric) && value.finite? }
        raise Error, "Invalid scores from inference service"
      end
      scores
    end

    private

    def post(endpoint, channel, payload)
      uri = URI.join(@url.chomp("/") + "/", endpoint)
      request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
      request.body = payload.merge(model: channel.model, revision: channel.revision).to_json
      http = Net::HTTP.new(uri.host, uri.port, nil)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 2
      indexing = payload.key?(:image) || endpoint == "document"
      http.read_timeout = indexing ? 120 : 5
      response = http.request(request)
      raise Error, "Inference service returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      parsed = JSON.parse(response.body)
      raise Error, "Invalid JSON object from inference service" unless parsed.is_a?(Hash)

      parsed
    rescue JSON::ParserError, Net::HTTPBadResponse, Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError => e
      raise Error, e.message
    end
  end
end
