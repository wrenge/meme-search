# Single owner of "who may see or change what".
#
# Single-user mode: every scope is the whole table and every permission check passes.
# Multi-user mode: every request needs a signed-in LibraryUser, and controllers must load
# records through these scopes rather than the bare models.
module LibraryAccess
  extend ActiveSupport::Concern

  # Extra multi-user filter: which part of the visible library to show.
  ALBUM_SCOPES = {
    "Whole library" => "library",
    "My memes" => "mine",
    "My albums" => "owned_albums",
    "My albums and shared albums" => "all_albums"
  }.freeze

  included do
    before_action :prevent_private_caching
    before_action :require_library_access
    helper_method :multi_user?, :current_library_user, :upload_allowed?, :admin_allowed?,
      :owns_meme?, :owned_tag_names, :owned_image_paths, :owned_bulk_operations, :writable_albums
  end

  private

  def multi_user?
    MultiUserMode.enabled?
  end

  def current_library_user
    return @current_library_user if defined?(@current_library_user)

    @current_library_user = (LibraryUser.from_session(session) if multi_user?)
  end

  def prevent_private_caching
    return unless multi_user?

    response.headers["Cache-Control"] = "private, no-store"
    # Keep the Origin header on same-origin forms for Rails CSRF checks.
    response.headers["Referrer-Policy"] = "same-origin"
  end

  def require_library_access
    if multi_user?
      deny_signed_out unless current_library_user
    elsif MultiUserMode.previous_installation?
      # Multi-user data must not be exposed by switching the flag off.
      head :service_unavailable
    end
  end

  def deny_signed_out
    if request.format.html? && request.get?
      redirect_to sign_in_path
    else
      head :unauthorized
    end
  end

  def upload_allowed?
    !multi_user? || current_library_user.can_upload?
  end

  def admin_allowed?
    !multi_user? || current_library_user.admin?
  end

  def require_upload_access
    head :forbidden unless upload_allowed?
  end

  def require_admin_access
    head :forbidden unless admin_allowed?
  end

  # Memes the viewer may see: their own plus memes in albums shared with them.
  def visible_memes
    multi_user? ? current_library_user.accessible_memes : ImageCore.all
  end

  # Memes the viewer may change.
  def owned_memes
    multi_user? ? current_library_user.image_cores : ImageCore.all
  end

  def owns_meme?(image_core)
    !multi_user? || image_core.image_path.library_user_id == current_library_user.id
  end

  def owned_image_paths
    multi_user? ? current_library_user.image_paths : ImagePath.all
  end

  def owned_tag_names
    multi_user? ? current_library_user.tag_names : TagName.all
  end

  def owned_bulk_operations
    multi_user? ? current_library_user.image_description_bulk_operations : ImageDescriptionBulkOperation.all
  end

  # Albums the viewer may add memes to (multi-user only).
  def writable_albums
    multi_user? ? current_library_user.writable_albums.includes(:library_user).order(:name) : MemeAlbum.none
  end

  def album_scoped_memes(scope)
    return visible_memes unless multi_user?

    case scope
    when "mine" then owned_memes
    when "owned_albums" then current_library_user.album_memes
    when "all_albums" then current_library_user.album_memes(include_shared: true)
    else visible_memes
    end
  end
end
