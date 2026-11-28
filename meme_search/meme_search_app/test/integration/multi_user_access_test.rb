require "test_helper"

class MultiUserAccessTest < ActionDispatch::IntegrationTest
  ISSUER = "https://sso.example.test/realms/home"
  TOKEN_URL = "#{ISSUER}/protocol/openid-connect/token"
  AUTH_URL = "#{ISSUER}/protocol/openid-connect/auth"
  CALLBACK = "/auth/oidc/callback"

  setup do
    @configuration = {
      "MEME_SEARCH_MULTI_USER" => "true",
      "MEME_SEARCH_OAUTH_CLIENT_ID" => "memo-client",
      "MEME_SEARCH_OAUTH_CLIENT_SECRET" => "test-secret",
      "MEME_SEARCH_OAUTH_ISSUER" => ISSUER,
      "MEME_SEARCH_OAUTH_REDIRECT_URI" => "https://search.example.test#{CALLBACK}"
    }
    @previous = @configuration.keys.to_h { |key| [key, ENV[key]] }
    ENV.update(@configuration)
    stub_discovery(ISSUER, AUTH_URL, TOKEN_URL)
  end

  teardown do
    ENV.update(@previous)
  end

  test "sign-in allows same-origin forms and prevents private caching" do
    get sign_in_path

    assert_response :success
    assert_equal "same-origin", response.headers["Referrer-Policy"]
    assert_equal "private, no-store", response.headers["Cache-Control"]
    assert_select "link[rel=stylesheet][href*='tailwind']"
    assert_select "link[rel=stylesheet][href*='application']"
    assert_select "nav#navbar"
    assert_select "form[action=?][data-turbo=false]", sign_in_path
    assert_select "a#library_users", count: 0
  end

  test "unknown OIDC emails do not create an account" do
    assert_no_difference "LibraryUser.count" do
      sign_in("unknown@example.com")
    end
    assert_redirected_to sign_in_path
  end

  test "DSM email without a verification claim matches only an approved account" do
    issuer = "https://dsm.example.test:8843/webman/sso"
    auth_url = "#{issuer}/authorize"
    token_url = "#{issuer}/token"
    ENV["MEME_SEARCH_OAUTH_ISSUER"] = "#{issuer}/.well-known/openid-configuration"
    stub_discovery(issuer, auth_url, token_url)

    assert_no_difference "LibraryUser.count" do
      sign_in("reader@example.com", issuer: issuer, auth_url: auth_url, token_url: token_url)
    end
    assert_redirected_to sign_in_path

    LibraryUser.create!(email: "reader@example.com", role: "readonly")
    sign_in("READER@example.com", issuer: issuer, auth_url: auth_url, token_url: token_url)
    assert_redirected_to library_path
  end

  test "discovery must identify the configured issuer" do
    stub_discovery(ISSUER, AUTH_URL, TOKEN_URL, returned_issuer: "https://other.example.test")
    post sign_in_path
    assert_redirected_to sign_in_path
  end

  test "the email verification flag does not affect an approved account" do
    user = LibraryUser.create!(email: "reader@example.com", role: "readonly")
    sign_in(user.email, overrides: { email_verified: false })
    assert_redirected_to library_path
  end

  test "disabled accounts cannot sign in" do
    user = LibraryUser.create!(email: "reader@example.com", role: "readonly", enabled: false)
    sign_in(user.email)
    assert_redirected_to sign_in_path
  end

  test "a callback with mismatched state does not exchange the authorization code" do
    post sign_in_path
    exchange = stub_request(:post, TOKEN_URL)
    get CALLBACK, params: { code: "test-code", state: "wrong-state" }

    assert_redirected_to sign_in_path
    assert_not_requested exchange
  end

  test "rejects OIDC tokens from another issuer or client and tokens with a stale nonce" do
    user = LibraryUser.create!(email: "reader@example.com", role: "readonly")
    [{ iss: "https://sso.example.test/realms/other" }, { aud: "another-client" },
      { nonce: "wrong-nonce" }, { exp: 1.minute.ago.to_i }].each do |claims|
      sign_in(user.email, overrides: claims)
      assert_redirected_to sign_in_path
    end
  end

  test "unrelated libraries are private and readonly caps a write grant" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    reader = LibraryUser.create!(email: "reader@example.com", role: "readonly")
    image_paths(:one).update_columns(library_user_id: owner.id)
    meme = image_cores(:one)
    album = owner.meme_albums.create!(name: "Shared")
    album.meme_album_items.create!(image_core: meme)

    sign_in("READER@example.com")
    assert_redirected_to library_path
    follow_redirect!
    assert_response :success
    assert_select "button#open_filters_button"
    assert_select "a#upload_images", count: 0
    assert_select "a#library_users", count: 0
    get library_media_path(meme)
    assert_response :not_found
    get library_path, params: { query: "this image says all the fucks" }
    assert_select "#search_list_image_cores img", count: 0
    get image_core_path(meme)
    assert_response :not_found

    album.meme_album_shares.create!(library_user: reader, permission: "rw")
    get album_path(album)
    assert_response :success
    assert_select "#index_image_cores img", count: 1
    delete remove_item_album_path(album, image_core_id: meme.id)
    assert_response :forbidden

    reader.update!(enabled: false)
    get library_path
    assert_redirected_to sign_in_path
  end

  test "a writable share allows removing an album item while keeping the original" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    editor = LibraryUser.create!(email: "editor@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    meme = image_cores(:one)
    album = owner.meme_albums.create!(name: "Shared")
    album.meme_album_items.create!(image_core: meme)
    share = album.meme_album_shares.create!(library_user: editor, permission: "ro")
    sign_in(editor.email)

    delete remove_item_album_path(album, image_core_id: meme.id)
    assert_response :forbidden

    share.update!(permission: "rw")
    assert_no_difference "ImageCore.count" do
      assert_difference "MemeAlbumItem.count", -1 do
        delete remove_item_album_path(album, image_core_id: meme.id)
      end
    end
    assert_redirected_to album_path(album)
    get library_media_path(meme)
    assert_response :not_found
  end

  test "keyword, vector and hybrid search respect owned and shared album scopes" do
    user = LibraryUser.create!(email: "searcher@example.com", role: "upload")
    other = LibraryUser.create!(email: "other@example.com", role: "upload")
    owned_path, other_path = image_paths(:one, :two)
    owned_path.update_columns(library_user_id: user.id)
    other_path.update_columns(library_user_id: other.id)
    ImageEmbedding.where(image_core_id: owned_path.image_cores.select(:id)).delete_all
    owned_album = user.meme_albums.create!(name: "Mine")
    shared_album = other.meme_albums.create!(name: "Shared")
    private_album = other.meme_albums.create!(name: "Private")
    vector = [1.0] + Array.new($embedding_dimensions - 1, 0.0)
    owned, unfiled, shared, private_meme = [owned_path, owned_path, other_path, other_path].each_with_index.map do |path, index|
      path.image_cores.create!(name: "banana-#{index}.jpg", description: "banana").tap do |meme|
        meme.image_embeddings.create!(snippet: "banana", embedding: vector)
      end
    end
    owned_album.meme_album_items.create!(image_core: owned)
    shared_album.meme_album_items.create!(image_core: shared)
    share = shared_album.meme_album_shares.create!(library_user: user, permission: "rw")
    shared_album.meme_album_items.create!(image_core: owned)
    share.update!(permission: "ro")
    private_album.meme_album_items.create!(image_core: private_meme)
    sign_in(user.email)

    hybrid = SearchRanking::Configuration.new("hybrid" => { "enabled" => true, "channels" => [
      { "model" => SearchRanking::Configuration.current.embedding_model, "input" => "snippets" },
      { "model" => "bm25", "input" => "description" }
    ] })
    ImageEmbedding.stub(:embed_text, vector) do
      assert_album_search("keyword", owned, shared, unfiled)
      assert_album_search("vector", owned, shared, unfiled)
      SearchRanking::Configuration.stub(:current, hybrid) do
        assert_album_search("vector", owned, shared, unfiled)
        share.destroy!
        get library_path, params: { query: "banana", mode: "vector", scope: "all_albums" }
        assert_search_results(owned)
      end
    end
  end

  private

  def assert_album_search(mode, owned, shared, unfiled)
    get library_path, params: { query: "banana", mode: mode, scope: "owned_albums" }
    assert_search_results(owned)
    assert_select 'select[name=scope] option[value=owned_albums][selected]'

    get library_path, params: { query: "banana", mode: mode, scope: "all_albums" }
    assert_search_results(owned, shared)

    get library_path, params: { query: "banana", mode: mode }
    assert_search_results(owned, shared, unfiled)
  end

  def assert_search_results(*memes)
    assert_response :success
    assert_select "#search_list_image_cores img", count: memes.size do |images|
      assert_equal memes.map { |meme| library_media_path(meme) }.sort, images.map { |image| image["src"] }.sort
    end
  end

  def stub_discovery(issuer, auth_url, token_url, returned_issuer: issuer)
    stub_request(:get, "#{issuer}/.well-known/openid-configuration").to_return(body: {
      issuer: returned_issuer, authorization_endpoint: auth_url, token_endpoint: token_url,
      token_endpoint_auth_methods_supported: ["client_secret_post"]
    }.to_json)
  end

  def sign_in(email, overrides: {}, issuer: ISSUER, auth_url: AUTH_URL, token_url: TOKEN_URL)
    post sign_in_path
    redirect = URI(response.location)
    assert_equal auth_url, redirect.dup.tap { |uri| uri.query = nil }.to_s
    flow = URI.decode_www_form(redirect.query).to_h
    assert_equal "S256", flow.fetch("code_challenge_method")
    claims = {
      iss: issuer, aud: "memo-client", sub: "oidc-account", nonce: flow.fetch("nonce"),
      exp: 5.minutes.from_now.to_i, iat: Time.current.to_i, email: email
    }.merge(overrides)
    header = Base64.urlsafe_encode64({ alg: "RS256" }.to_json, padding: false)
    payload = Base64.urlsafe_encode64(claims.to_json, padding: false)
    stub_request(:post, token_url)
      .with { |request| URI.decode_www_form(request.body).to_h.fetch("code_verifier").present? }
      .to_return(body: { id_token: "#{header}.#{payload}.test-signature" }.to_json)
    get CALLBACK, params: { code: "test-code", state: flow.fetch("state") }
  end
end
