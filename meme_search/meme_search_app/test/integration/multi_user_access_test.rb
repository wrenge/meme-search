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
    @previous = @configuration.keys.to_h { |key| [ key, ENV[key] ] }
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
    assert_select "#settings_users_tab", count: 0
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
    assert_redirected_to root_path
  end

  test "discovery must identify the configured issuer" do
    stub_discovery(ISSUER, AUTH_URL, TOKEN_URL, returned_issuer: "https://other.example.test")
    post sign_in_path
    assert_redirected_to sign_in_path
  end

  test "the email verification flag does not affect an approved account" do
    user = LibraryUser.create!(email: "reader@example.com", role: "readonly")
    sign_in(user.email, overrides: { email_verified: false })
    assert_redirected_to root_path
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
    [ { iss: "https://sso.example.test/realms/other" }, { aud: "another-client" },
      { nonce: "wrong-nonce" }, { exp: 1.minute.ago.to_i } ].each do |claims|
      sign_in(user.email, overrides: claims)
      assert_redirected_to sign_in_path
    end
  end

  test "signed-out visitors are sent to sign-in and see no navigation links" do
    get root_path
    assert_redirected_to sign_in_path
    get root_path, params: { q: "bunny" }
    assert_redirected_to sign_in_path
    get sign_in_path
    assert_select "#navigation a", count: 0
  end

  test "base pages are shared and show only the signed-in user's library" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    other = LibraryUser.create!(email: "other@example.com", role: "upload")
    own_path, other_path = image_paths(:one, :two)
    own_path.update_columns(library_user_id: owner.id)
    other_path.update_columns(library_user_id: other.id)
    sign_in(owner.email)
    follow_redirect!

    assert_response :success
    assert_select "button#advanced_search_button"
    assert_select "#masonry_image_cores img", count: own_path.image_cores.count
    assert_select "#masonry_image_cores img[src=?]", media_image_core_path(image_cores(:one))
    assert_select "a#upload_images"
    assert_select "a#albums"
    assert_select "a#settings"
    assert_select "#settings_users_tab", count: 0
    assert_select "#current_user_email", text: owner.email

    assert_select "select#library_scope_select"
    assert_select "#user_menu form[action=?] button#sign_out", sign_out_path
    get image_core_path(image_cores(:one))
    assert_response :success
    get edit_image_core_path(image_cores(:one))
    assert_response :success

    foreign = image_cores(:three)
    get image_core_path(foreign)
    assert_response :not_found
    get media_image_core_path(foreign)
    assert_response :not_found
    get edit_image_core_path(foreign)
    assert_response :not_found
    patch image_core_path(foreign), params: { image_core: { description: "hijacked" } }
    assert_response :not_found
    delete image_core_path(foreign)
    assert_response :not_found
    post generate_description_image_core_path(foreign)
    assert_response :not_found
    assert_equal "this image has a bunny saying no", foreign.reload.description

    get root_path, params: { q: "bunny" }
    assert_response :success
    assert_empty media_sources
  end

  test "readonly users browse shared albums without upload or settings access" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    reader = LibraryUser.create!(email: "reader@example.com", role: "readonly")
    image_paths(:one).update_columns(library_user_id: owner.id)
    meme = image_cores(:one)
    album = owner.meme_albums.create!(name: "Shared")
    album.meme_album_items.create!(image_core: meme)

    sign_in("READER@example.com")
    follow_redirect!
    assert_select "a#upload_images", count: 0
    assert_select "a#settings[href=?]", about_path
    assert_select "#masonry_image_cores img", count: 0
    [ new_image_upload_path, settings_tag_names_path, settings_image_paths_path, settings_image_to_texts_path ].each do |path|
      get path
      assert_response :forbidden, path
    end
    get image_core_path(meme)
    assert_response :not_found

    share = album.meme_album_shares.create!(library_user: reader, permission: "rw")
    get root_path
    assert_select "#masonry_image_cores img", count: 1
    get image_core_path(meme)
    assert_response :success
    assert_select "#edit_meme, #delete_meme, #meme_more_button", count: 0
    assert_select "#image_core_detail_#{meme.id} form", count: 0
    get album_path(album)
    assert_response :success
    assert_select "#masonry_image_cores img", count: 1
    delete remove_items_album_path(album), params: { image_core_ids: [ meme.id ] }
    assert_response :forbidden
    get edit_image_core_path(meme)
    assert_response :not_found

    share.destroy!
    reader.update!(enabled: false)
    get root_path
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

    delete remove_items_album_path(album), params: { image_core_ids: [ meme.id ] }
    assert_response :forbidden

    share.update!(permission: "rw")
    assert_no_difference "ImageCore.count" do
      assert_difference "MemeAlbumItem.count", -1 do
        delete remove_items_album_path(album), params: { image_core_ids: [ meme.id ] }
      end
    end
    assert_redirected_to album_path(album)
    get media_image_core_path(meme)
    assert_response :not_found
  end

  test "owners add their memes to albums from the meme page" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    album = owner.meme_albums.create!(name: "Favorites")
    sign_in(owner.email)

    get albums_path
    assert_select "#album_#{album.id}", text: /Favorites/
    get image_core_path(image_cores(:one))
    assert_select "#add_to_albums_button[data-dialog-id-param=album_picker_dialog]"
    assert_select "#album_picker_dialog form[action=?] input[name='album_ids[]'][value=?]", add_items_albums_path, album.id.to_s
    assert_difference "album.meme_album_items.count", 1 do
      post add_items_albums_path, params: { album_ids: [ album.id ], image_core_ids: [ image_cores(:one).id ] }
    end
    assert_no_difference "MemeAlbumItem.count" do
      post add_items_albums_path, params: { album_ids: [ album.id ], image_core_ids: [ image_cores(:three).id ] }
    end
  end

  test "add to albums puts selected memes into several writable albums and a new one" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    other = LibraryUser.create!(email: "other@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    image_paths(:two).update_columns(library_user_id: other.id)
    own = owner.meme_albums.create!(name: "Mine")
    writable = other.meme_albums.create!(name: "Team")
    writable.meme_album_shares.create!(library_user: owner, permission: "rw")
    readable = other.meme_albums.create!(name: "Look only")
    readable.meme_album_shares.create!(library_user: owner, permission: "ro")
    sign_in(owner.email)

    get root_path
    assert_select "#selection_add_to_album[data-dialog-id-param=album_picker_dialog]"
    assert_select "#album_picker_list input[value=?]", writable.id.to_s
    assert_select "#album_picker_list input[value=?]", readable.id.to_s, count: 0

    mine = [ image_cores(:one), image_cores(:two) ]
    post add_items_albums_path, params: {
      album_ids: [ own.id, writable.id, readable.id ],
      image_core_ids: mine.map(&:id) + [ image_cores(:three).id ],
      new_album_name: "Fresh"
    }

    fresh = owner.meme_albums.find_by!(name: "Fresh")
    [ own, writable, fresh ].each { |album| assert_equal mine.map(&:id).sort, album.image_cores.ids.sort }
    assert_empty readable.image_cores
  end

  test "album page manages memes, sharing and selection removal" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    friend = LibraryUser.create!(email: "friend@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    album = owner.meme_albums.create!(name: "Favorites")
    album.meme_album_items.create!(image_core: image_cores(:one))
    album.meme_album_items.create!(image_core: image_cores(:two))
    sign_in(owner.email)

    get album_path(album)
    assert_select "#add_memes_button"
    assert_select "#share_album_button"
    assert_select "form button#delete_album"
    assert_select "#selection_bar form[action=?]", remove_items_album_path(album)
    assert_select "#share_user_select option[value=?]", friend.id.to_s
    assert_select "#masonry_image_cores a[href=?]", image_core_path(image_cores(:one), album_id: album.id)
    assert_select "form#meme_search_form[action=?][data-turbo-frame=album_memes]", album_path(album)
    assert_select "form#picker_meme_search_form[action=?][data-turbo-frame=album_picker]", picker_album_path(album)

    get album_path(album, q: "pills")
    assert_select "#masonry_image_cores [data-meme-id=?]", image_cores(:two).id.to_s
    assert_select "#masonry_image_cores [data-meme-id=?]", image_cores(:one).id.to_s, count: 0
    get album_path(album, q: "zebra")
    assert_select "#album_no_matches"

    get image_core_path(image_cores(:one), album_id: album.id)
    assert_select "#back_to_memes[href=?]", album_path(album)
    assert_select "#previous_meme[href=?]", image_core_path(image_cores(:two), album_id: album.id) if image_cores(:two).id > image_cores(:one).id
    assert_select "#next_meme[href=?]", image_core_path(image_cores(:two), album_id: album.id) if image_cores(:two).id < image_cores(:one).id

    album.meme_album_items.find_by!(image_core: image_cores(:two)).destroy!
    get picker_album_path(album), headers: { "Turbo-Frame" => "album_picker" }
    assert_select "turbo-frame#album_picker [data-meme-id=?]", image_cores(:two).id.to_s
    assert_select "turbo-frame#album_picker [data-meme-id=?]", image_cores(:one).id.to_s, count: 0
    get picker_album_path(album, q: "no match at all")
    assert_select "[data-selection-target=item]", count: 0

    post share_album_path(album), params: { library_user_id: friend.id, permission: "rw" }
    assert_equal "rw", album.meme_album_shares.find_by!(library_user: friend).permission
    post share_album_path(album), params: { library_user_id: friend.id, permission: "ro" }
    assert_equal "ro", album.meme_album_shares.find_by!(library_user: friend).permission
    get album_path(album)
    assert_select "#album_share_#{friend.id} select option[selected][value=ro]"

    delete remove_items_album_path(album), params: { image_core_ids: [ image_cores(:one).id ] }
    assert_empty album.reload.image_cores
  end

  test "media is served from the private media root only to users who can see it" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    meme = image_cores(:one)
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "example_memes_1"))
      FileUtils.cp(Rails.root.join("public/memes/example_memes_1", meme.name), File.join(root, "example_memes_1"))
      with_env("MEME_SEARCH_MEDIA_ROOT" => root) do
        sign_in(owner.email)
        get media_image_core_path(meme)
        assert_response :success
        assert_equal "image/jpeg", response.media_type
        assert_equal "nosniff", response.headers["X-Content-Type-Options"]
      end
    end
  end

  test "uploads land in the user's private library without queueing descriptions" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    jpeg = Base64.decode64("/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAv/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAAX/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCwAA//2Q==")
    Dir.mktmpdir do |root|
      with_env("MEME_SEARCH_MEDIA_ROOT" => root) do
        sign_in(owner.email)
        upload = Rack::Test::UploadedFile.new(StringIO.new(jpeg), "image/jpeg", original_filename: "cat.jpg")
        assert_difference "owner.image_cores.count", 1 do
          assert_no_enqueued_jobs do
            post image_uploads_path, params: { files: [ upload ] }
          end
        end
        assert_response :success
        meme = owner.image_cores.last
        assert_equal ImagePath.library_upload_directory_name(owner), meme.image_path.name
        assert_equal media_image_core_path(meme), response.parsed_body["success"].first["path"]
        assert File.file?(File.join(root, meme.image_path.name, meme.name))
      end
    end
  end

  test "tags, paths and bulk operations are private to their owner" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    other = LibraryUser.create!(email: "other@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    image_paths(:two).update_columns(library_user_id: other.id)
    foreign_tag = other.tag_names.create!(name: "secret", color: "#000000")
    other_operation = other.image_description_bulk_operations.create!(provider: "local", started_at: Time.current)
    sign_in(owner.email)

    get settings_tag_names_path
    assert_response :success
    assert_no_match "secret", response.body
    get settings_tag_name_path(foreign_tag)
    assert_response :not_found
    post settings_tag_names_path, params: { tag_name: { name: "secret", color: "#ffffff" } }
    assert_equal owner.id, TagName.find_by!(name: "secret", library_user: owner).library_user_id

    patch image_core_path(image_cores(:one)), params: { image_core: { description: "mine", selected_tag_names: "secret" } }
    assert_equal [ owner.id ], image_cores(:one).reload.image_tags.map { |tag| tag.tag_name.library_user_id }

    get settings_image_paths_path
    assert_select "#image_paths", text: /example_memes_1/
    assert_no_match "example_memes_2", response.body
    get settings_image_path_path(image_paths(:two))
    assert_response :not_found
    get new_settings_image_path_path
    assert_response :forbidden

    get bulk_operation_status_image_cores_path
    assert_response :not_found
    assert other_operation.reload.active?
  end

  test "search and filters respect owned and shared album scopes" do
    user = LibraryUser.create!(email: "searcher@example.com", role: "upload")
    other = LibraryUser.create!(email: "other@example.com", role: "upload")
    owned_path, other_path = image_paths(:one, :two)
    owned_path.update_columns(library_user_id: user.id)
    other_path.update_columns(library_user_id: other.id)
    ImageEmbedding.where(image_core_id: owned_path.image_cores.select(:id)).delete_all
    owned_album = user.meme_albums.create!(name: "Mine")
    shared_album = other.meme_albums.create!(name: "Shared")
    private_album = other.meme_albums.create!(name: "Private")
    vector = [ 1.0 ] + Array.new($embedding_dimensions - 1, 0.0)
    owned, unfiled, shared, private_meme = [ owned_path, owned_path, other_path, other_path ].each_with_index.map do |path, index|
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
      assert_album_search("0", owned, shared, unfiled)
      assert_album_search("1", owned, shared, unfiled)
      SearchRanking::Configuration.stub(:current, hybrid) do
        assert_album_search("1", owned, shared, unfiled)
        share.destroy!
        search("1", "all_albums")
        assert_equal [ media_image_core_path(owned) ], media_sources
      end
    end

    get root_path, params: { scope: "all_albums" }
    assert_select "#masonry_image_cores img", count: 1
    assert_select "#masonry_image_cores img[src=?]", media_image_core_path(owned)
  end

  test "admins manage users from the list and details pages" do
    admin = LibraryUser.create!(email: "admin@example.com", role: "admin")
    member = LibraryUser.create!(email: "member@example.com", role: "upload")
    sign_in(admin.email)

    get library_users_path
    assert_response :success
    assert_select "#settings_tabs a#settings_users_tab[href=?]", library_users_path
    assert_select "#settings_tabs a#settings_about_tab[href=?]", about_path
    assert_select "#library_user_#{member.id} a[href=?]", library_user_path(member)
    get library_user_path(member)
    assert_response :success
    assert_select "#remove_user"
    get library_user_path(admin)
    assert_select "#remove_user", count: 0

    patch library_user_path(member), params: { library_user: { role: "readonly", enabled: "0" } }
    assert_redirected_to library_user_path(member)
    assert member.reload.role_readonly?
    assert_not member.enabled?

    patch library_user_path(admin), params: { library_user: { role: "readonly" } }
    assert_response :forbidden
    delete library_user_path(admin), params: { content: "delete", confirm_email: admin.email }
    assert_response :forbidden
    assert admin.reload.admin?
  end

  test "admins add directories for a chosen owner and manage global model settings" do
    admin = LibraryUser.create!(email: "admin@example.com", role: "admin")
    member = LibraryUser.create!(email: "member@example.com", role: "upload")
    sign_in(admin.email)

    get settings_image_to_texts_path
    assert_response :success
    get new_settings_image_path_path
    assert_response :success
    assert_select "select[name=?] option[value=?]", "image_path[library_user_id]", member.id.to_s

    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "member_memes"))
      with_env("MEME_SEARCH_MEDIA_ROOT" => root) do
        post settings_image_paths_path, params: { image_path: { name: "member_memes", library_user_id: member.id } }
      end
    end
    assert_equal member.id, ImagePath.find_by!(name: "member_memes").library_user_id
    get settings_image_paths_path
    assert_select "#image_paths", text: /member@example.com/
  end

  test "non-admins cannot open user management" do
    member = LibraryUser.create!(email: "member@example.com", role: "upload")
    sign_in(member.email)
    get library_users_path
    assert_response :forbidden
    get library_user_path(member)
    assert_response :forbidden
  end

  test "removing a user can transfer their content to another user" do
    admin = LibraryUser.create!(email: "admin@example.com", role: "admin")
    leaving = LibraryUser.create!(email: "leaving@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: leaving.id)
    meme = image_cores(:one)
    leaving_tag = leaving.tag_names.create!(name: "funny", color: "#ff0000")
    admin_tag = admin.tag_names.create!(name: "funny", color: "#00ff00")
    solo_tag = leaving.tag_names.create!(name: "solo", color: "#0000ff")
    meme.image_tags.delete_all
    meme.image_tags.create!(tag_name: leaving_tag)
    album = leaving.meme_albums.create!(name: "Leaving album")
    album.meme_album_shares.create!(library_user: admin, permission: "ro")
    sign_in(admin.email)

    delete library_user_path(leaving), params: { content: "transfer" }
    assert_redirected_to library_user_path(leaving)
    assert LibraryUser.exists?(leaving.id)

    assert_no_difference "ImageCore.count" do
      delete library_user_path(leaving), params: { content: "transfer", transfer_to_id: admin.id }
    end
    assert_redirected_to library_users_path
    assert_not LibraryUser.exists?(leaving.id)
    assert_equal admin.id, image_paths(:one).reload.library_user_id
    assert_equal admin.id, album.reload.library_user_id
    assert_empty album.meme_album_shares
    assert_equal [ admin_tag.id ], meme.reload.image_tags.pluck(:tag_name_id)
    assert_not TagName.exists?(leaving_tag.id)
    assert_equal admin.id, solo_tag.reload.library_user_id
  end

  test "removing a user can delete their content after typing their email" do
    admin = LibraryUser.create!(email: "admin@example.com", role: "admin")
    leaving = LibraryUser.create!(email: "leaving@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: leaving.id)
    leaving.tag_names.create!(name: "funny", color: "#ff0000")
    leaving.meme_albums.create!(name: "Leaving album").meme_album_items.create!(image_core: image_cores(:one))
    stub_request(:delete, /\/remove_job\//)
    sign_in(admin.email)

    Dir.mktmpdir do |root|
      upload_dir = File.join(root, ImagePath.library_upload_directory_name(leaving))
      FileUtils.mkdir_p(upload_dir)
      File.write(File.join(upload_dir, "a.jpg"), "x")
      FileUtils.mkdir_p(File.join(root, "example_memes_1"))
      kept_file = File.join(root, "example_memes_1", "keep.jpg")
      File.write(kept_file, "x")

      with_env("MEME_SEARCH_MEDIA_ROOT" => root) do
        delete library_user_path(leaving), params: { content: "delete", confirm_email: "wrong@example.com" }
        assert_redirected_to library_user_path(leaving)
        assert LibraryUser.exists?(leaving.id)

        delete library_user_path(leaving), params: { content: "delete", confirm_email: " Leaving@example.com " }
        assert_redirected_to library_users_path
      end
      assert_not LibraryUser.exists?(leaving.id)
      assert_not ImagePath.exists?(image_paths(:one).id)
      assert_equal 0, ImageCore.where(image_path_id: image_paths(:one).id).count
      assert_equal 0, TagName.where(library_user_id: leaving.id).count
      assert_equal 0, MemeAlbum.where(library_user_id: leaving.id).count
      assert_not File.exist?(upload_dir)
      assert File.exist?(kept_file)
    end
  end

  test "cable connections require a signed-in user and stream only their updates" do
    owner = LibraryUser.create!(email: "owner@example.com", role: "upload")
    image_paths(:one).update_columns(library_user_id: owner.id)
    meme = image_cores(:one)

    assert_broadcasts ImageCore.stream_name("image_status_channel", owner.id), 1 do
      assert_broadcasts "image_status_channel", 0 do
        meme.broadcast_status
      end
    end
  end

  private

  def assert_album_search(checkbox_value, owned, shared, unfiled)
    search(checkbox_value, "owned_albums")
    assert_equal [ media_image_core_path(owned) ], media_sources

    search(checkbox_value, "all_albums")
    assert_equal [ owned, shared ].map { |meme| media_image_core_path(meme) }.sort, media_sources

    search(checkbox_value, "library")
    assert_equal [ owned, shared, unfiled ].map { |meme| media_image_core_path(meme) }.sort, media_sources
  end

  def search(checkbox_value, scope)
    get root_path, params: { q: "banana", mode: (checkbox_value == "1" ? "vector" : nil), scope: scope }.compact
    assert_response :success
  end

  # Image sources in the meme grid of the main view.
  def media_sources
    css_select("#masonry_image_cores img").map { |img| img["src"] }.select { |src| src.end_with?("/media") }.sort
  end

  def with_env(values)
    previous = values.keys.to_h { |key| [ key, ENV[key] ] }
    ENV.update(values)
    yield
  ensure
    ENV.update(previous)
  end

  def stub_discovery(issuer, auth_url, token_url, returned_issuer: issuer)
    stub_request(:get, "#{issuer}/.well-known/openid-configuration").to_return(body: {
      issuer: returned_issuer, authorization_endpoint: auth_url, token_endpoint: token_url,
      token_endpoint_auth_methods_supported: [ "client_secret_post" ]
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
