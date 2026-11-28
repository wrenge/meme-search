class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  include Pagy::Backend
  include LibraryAccess

  private

  # Ids from a list param (image_core_ids[]=1&image_core_ids[]=2 or "1,2").
  def id_list_param(key)
    Array(params[key]).flat_map { |value| value.to_s.split(",") }.map(&:strip).grep(/\A\d+\z/)
  end
end
