require "base64"
require "digest"
require "json"
require "net/http"
require "uri"

class OidcLogin
  class Error < StandardError; end

  CALLBACK_PATH = "/auth/oidc/callback"
  DISCOVERY_SUFFIX = "/.well-known/openid-configuration"

  def initialize
    configured_url = ENV.fetch("MEME_SEARCH_OAUTH_ISSUER")
    issuer_url = configured_url.delete_suffix(DISCOVERY_SUFFIX)
    @issuer = secure_uri(issuer_url, https_only: true).to_s
    @client_id = ENV.fetch("MEME_SEARCH_OAUTH_CLIENT_ID")
    @client_secret = ENV.fetch("MEME_SEARCH_OAUTH_CLIENT_SECRET")
    redirect = secure_uri(ENV.fetch("MEME_SEARCH_OAUTH_REDIRECT_URI"))
    raise Error, "Use #{CALLBACK_PATH} for the redirect URL" unless redirect.path == CALLBACK_PATH
    raise Error, "Configure OIDC client credentials" if @client_id.blank? || @client_secret.blank?

    @redirect_uri = redirect.to_s
  end

  def authorization_url(state:, nonce:, verifier:)
    uri = endpoint("authorization_endpoint")
    uri.query = URI.encode_www_form(
      client_id: @client_id, redirect_uri: @redirect_uri, response_type: "code",
      scope: "openid email", state: state, nonce: nonce, code_challenge_method: "S256",
      code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false)
    )
    uri.to_s
  end

  def email(code:, nonce:, verifier:)
    token_url = endpoint("token_endpoint")
    exchange = Net::HTTP::Post.new(token_url)
    form = {
      redirect_uri: @redirect_uri, grant_type: "authorization_code", code: code, code_verifier: verifier
    }
    methods = metadata.fetch("token_endpoint_auth_methods_supported", ["client_secret_basic"])
    if Array(methods).include?("client_secret_post")
      form.merge!(client_id: @client_id, client_secret: @client_secret)
    elsif Array(methods).include?("client_secret_basic")
      exchange.basic_auth(URI.encode_www_form_component(@client_id), URI.encode_www_form_component(@client_secret))
    else
      raise Error, "OIDC provider does not support client secret authentication"
    end
    exchange.set_form_data(form)
    claims = id_token_claims(request_json(token_url, exchange).fetch("id_token"))
    unless valid_claims?(claims, nonce) && claims["email"].is_a?(String) && claims["email"].present?
      raise Error, "OIDC provider did not return an acceptable email"
    end

    claims.fetch("email")
  end

  private

  def secure_uri(value, https_only: false)
    uri = URI(value)
    allowed_scheme = uri.is_a?(URI::HTTPS) || (!https_only && uri.is_a?(URI::HTTP) && %w[localhost 127.0.0.1].include?(uri.host))
    unless allowed_scheme && uri.host.present? && !uri.userinfo && !uri.query && !uri.fragment
      raise Error, "Configure a valid HTTPS URL"
    end
    uri
  rescue URI::Error, ArgumentError
    raise Error, "Configure a valid HTTPS URL"
  end

  def endpoint(name)
    secure_uri(metadata.fetch(name), https_only: true)
  end

  def metadata
    @metadata ||= begin
      discovery_url = URI("#{@issuer.delete_suffix("/")}#{DISCOVERY_SUFFIX}")
      document = request_json(discovery_url, Net::HTTP::Get.new(discovery_url))
      raise Error, "OIDC discovery issuer does not match configuration" unless document["issuer"] == @issuer

      document
    end
  end

  def id_token_claims(token)
    parts = token.is_a?(String) ? token.split(".", -1) : []
    raise Error, "OIDC provider did not return a signed ID token" unless parts.size == 3 && parts.all?(&:present?)

    # OIDC Core §3.1.3.7 allows TLS validation in place of signature verification
    # for an ID token received directly from the configured issuer's token endpoint.
    JSON.parse(Base64.urlsafe_decode64(parts[1]))
  rescue ArgumentError, JSON::ParserError
    raise Error, "Invalid OIDC ID token"
  end

  def valid_claims?(claims, nonce)
    claims.is_a?(Hash) && claims["iss"] == @issuer && Array(claims["aud"]) == [@client_id] &&
      claims.fetch("azp", @client_id) == @client_id && claims["sub"].is_a?(String) && claims["sub"].present? &&
      claims["exp"].is_a?(Integer) && claims["exp"] > Time.current.to_i &&
      claims["iat"].is_a?(Integer) && claims["iat"] <= 1.minute.from_now.to_i &&
      claims["nonce"].is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(claims["nonce"], nonce)
  end

  def request_json(uri, request)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, verify_mode: OpenSSL::SSL::VERIFY_PEER,
      open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end
    raise Error, "OIDC provider sign-in failed" unless response.is_a?(Net::HTTPSuccess)

    data = JSON.parse(response.body)
    raise Error, "OIDC provider sign-in failed" unless data.is_a?(Hash)

    data
  rescue JSON::ParserError, IOError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError
    raise Error, "OIDC provider request failed"
  end
end
