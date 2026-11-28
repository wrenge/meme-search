module MultiUser
  class BaseController < ApplicationController
    skip_before_action :redirect_legacy_pages
    before_action :prevent_private_caching
    before_action :require_multi_user_mode
    before_action :require_library_user
    helper_method :library_user

    private

    def prevent_private_caching
      response.headers["Cache-Control"] = "private, no-store"
      # Keep the Origin header on same-origin forms for Rails CSRF checks.
      response.headers["Referrer-Policy"] = "same-origin"
    end

    def require_multi_user_mode
      head :not_found unless MultiUserMode.enabled?
    end

    def require_library_user
      redirect_to sign_in_path unless library_user
    end

    def library_user
      return @library_user if defined?(@library_user)

      @library_user = if session[:library_user_id] && session[:library_expires_at].to_i > Time.current.to_i
        LibraryUser.find_by(id: session[:library_user_id], enabled: true, session_version: session[:library_session_version])
      end
    end

    def require_upload
      head :forbidden unless library_user.can_upload?
    end

    def require_admin
      head :forbidden unless library_user.admin?
    end
  end
end
