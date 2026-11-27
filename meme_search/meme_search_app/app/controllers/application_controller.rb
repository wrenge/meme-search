class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  include Pagy::Backend
  before_action :redirect_legacy_pages

  private

  def redirect_legacy_pages
    unless MultiUserMode.enabled?
      return head :service_unavailable if MultiUserMode.previous_installation?
      return
    end
    return redirect_to library_path if request.get? && request.path == root_path

    head :not_found
  end
end
