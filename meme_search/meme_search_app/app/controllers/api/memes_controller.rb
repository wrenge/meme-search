module Api
  # POST /api/memes
  # Accepts a single image (multipart field `file`, or first of `files`), saves it into the
  # direct-uploads meme directory, creates the ImageCore record, and queues description
  # generation. Authenticated via bearer token (see Api::BaseController).
  class MemesController < BaseController
    def create
      return head :service_unavailable if !MultiUserMode.enabled? && MultiUserMode.previous_installation?

      file = params[:file] || Array(params[:files]).first

      library_user = if MultiUserMode.enabled?
        LibraryUser.find_by(email: ENV["MEME_SEARCH_BOT_UPLOAD_EMAIL"], enabled: true)
      end
      result = MemeApiIntake.new(file, library_user: library_user).call

      if result.success?
        render json: {
          status: "queued",
          id: result.image_core.id,
          filename: result.filename
        }, status: :created
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
