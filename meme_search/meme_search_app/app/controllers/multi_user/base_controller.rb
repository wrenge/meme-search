module MultiUser
  # Features that exist only in multi-user mode (sign-in, albums, user management).
  class BaseController < ApplicationController
    prepend_before_action :require_multi_user_mode

    private

    def require_multi_user_mode
      head :not_found unless MultiUserMode.enabled?
    end
  end
end
