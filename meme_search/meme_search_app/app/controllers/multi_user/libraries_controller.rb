module MultiUser
  class LibrariesController < BaseController
    before_action :require_upload, only: :upload
    SEARCH_SCOPES = {
      "Whole library" => "library",
      "My albums" => "owned_albums",
      "My albums and shared albums" => "all_albums"
    }.freeze

    def show
      search = params.permit(:query, :mode, :scope, :view)
      @query = search[:query].to_s.strip.first(200)
      @mode = search[:mode] == "vector" ? "vector" : "keyword"
      @search_scope = SEARCH_SCOPES.value?(search[:scope]) ? search[:scope] : "library"
      @search_scopes = SEARCH_SCOPES
      @library_view = %w[about albums search upload].find { |view| view == search[:view] }
      @library_view ||= @query.present? ? "search" : "all"

      case @library_view
      when "about"
        return
      when "albums"
        @albums = library_user.accessible_albums.order(:name)
        return
      when "upload"
        return require_upload
      end
      return if @library_view == "search" && @query.blank?

      scope = case @search_scope
      when "owned_albums" then library_user.album_memes
      when "all_albums" then library_user.album_memes(include_shared: true)
      else library_user.accessible_memes
      end
      @memes = if @query.blank?
        @pagy, memes = pagy(scope.order(id: :desc), limit: 50)
        memes
      elsif @mode == "vector"
        MemeSearchQuery.vector(@query, limit: 20, scope: scope)
      else
        MemeSearchQuery.keyword(MemeSearchQuery.remove_stopwords(@query), limit: 20, scope: scope)
      end
    end

    def upload
      result = MemeApiIntake.new(params[:file], library_user: library_user).call
      flash[result.success? ? :notice : :alert] = result.success? ? "Image uploaded." : "Image upload failed."
      redirect_to library_path, status: :see_other
    end

    def media
      meme = library_user.accessible_memes.find(params[:id])
      root = MultiUserMode.media_root
      file = root.join(meme.image_path.name, meme.name).cleanpath
      return head :not_found unless file.to_s.start_with?(root.to_s + File::SEPARATOR) && file.realpath == file && file.file?

      mime = Marcel::MimeType.for(file)
      return head :not_found unless %w[image/jpeg image/png image/webp image/gif].include?(mime)

      response.headers["X-Content-Type-Options"] = "nosniff"
      send_file file, type: mime, disposition: "inline", filename: meme.name
    rescue Errno::ENOENT, Errno::EACCES, Errno::ELOOP
      head :not_found
    end
  end
end
