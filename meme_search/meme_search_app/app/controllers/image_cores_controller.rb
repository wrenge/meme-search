require "uri"
require "net/http"
require "json"

class ImageCoresController < ApplicationController
  rate_limit to: 20, within: 1.minute, only: [ :search ], with: -> { redirect_to root_path, alert: "Too many requests. Please try again" }
  before_action :set_visible_image_core, only: %i[ show media ]
  before_action :set_image_core, only: %i[ edit update destroy generate_description generate_stopper refresh_vectors ]
  skip_before_action :verify_authenticity_token, only: [ :description_receiver, :status_receiver ]
  skip_before_action :require_library_access, only: [ :description_receiver, :status_receiver ]

  def status_receiver
    attempt = verified_callback_attempt
    return head :unauthorized unless attempt

    status = callback_data[:status].to_i
    changed =
      case status
      when ImageCore.statuses[:not_started]
        attempt.cancel!
      when ImageCore.statuses[:in_queue]
        attempt.mark_queued!
      when ImageCore.statuses[:processing]
        attempt.transition_to_processing!
      when ImageCore.statuses[:done]
        attempt.active?
      when ImageCore.statuses[:failed]
        attempt.fail_with_error!(callback_data[:error_message].presence || "Local image description generation failed.")
      else
        return head :unprocessable_entity
      end

    attempt.image_core.reload.broadcast_status if changed

    head :ok
  end

  def description_receiver
    attempt = verified_callback_attempt
    return head :unauthorized unless attempt

    description = callback_data[:description]

    if attempt.succeed_with_description!(description)
      image_core = attempt.image_core.reload
      # update view with newly generated description
      image_core.broadcast_description(description)

      # re-compute embeddings
      image_core.refresh_description_embeddings
    end

    head :ok
  end

  def generate_description
    status = @image_core.status
    if status != "in_queue" && status != "processing"
      configuration = ImageDescriptionProviders::Configuration.current
      provider = ImageDescriptionProviders::Factory.build(configuration)
      result =
        if provider.queued_provider?
          provider.generate(@image_core)
        else
          begin
            attempt = @image_core.start_description_generation_attempt!(
              provider: provider_name(provider, configuration),
              provider_settings: configuration.job_options
            )
            @image_core.update!(status: :in_queue)
            GenerateImageDescriptionJob.perform_later(@image_core.id, configuration.job_options, attempt.id)
            ImageDescriptionProviders::Result.new(success: true, message: "Queued description generation.", queued: true)
          rescue StandardError => e
            Rails.logger.error "Failed to queue description for image #{@image_core.id}: #{e.class}: #{e.message}"
            attempt&.fail_with_error!(e.message)
            @image_core.update(status: :failed) unless attempt
            ImageDescriptionProviders::Result.new(success: false, message: e.message, queued: false)
          end
        end

      respond_to do |format|
        if result.success?
          flash[:notice] = result.message if result.message.present?
          format.html { redirect_back_or_to root_path }
        else
          flash[:alert] = result.message
          format.html { redirect_back_or_to root_path }
        end
      end
    else
      respond_to do |format|
        flash[:alert] = "Image currently in queue for text description generation or processing."
        format.html { redirect_back_or_to root_path }
      end
    end
  end


  def generate_stopper
    status = @image_core.status
    if status == "in_queue"
      if queued_provider_for_cancel?(@image_core)
        @image_core.cancel_active_description_generation_attempt!

        # send request
        uri = URI.parse("http://image_to_text_generator:8000/remove_job/#{@image_core.id}")
        http = Net::HTTP.new(uri.host, uri.port)

        # Try to make a request to the first URI
        request = Net::HTTP::Delete.new(uri.request_uri)
        request["Content-Type"] = "application/json"
        response = http.request(request)

        respond_to do |format|
          if response.is_a?(Net::HTTPSuccess)
            flash[:notice] = "Removing from process queue."
            format.html { redirect_back_or_to root_path }
          else
            flash[:alert] = "Error: #{response.code} - #{response.message}"
            format.html { redirect_back_or_to root_path }
          end
        end
      else
        @image_core.cancel_active_description_generation_attempt!
        respond_to do |format|
          flash[:notice] = "Removed from process queue."
          format.html { redirect_back_or_to root_path }
        end
      end
    else
      respond_to do |format|
        flash[:alert] = "Image currently in queue for text description generation or processing."
        format.html { redirect_back_or_to root_path }
      end
    end
  end

  def bulk_generate_descriptions
    images_without_descriptions =
      if params[:image_core_ids].present?
        # Explicit selection: (re)generate every selected meme that is not already being processed.
        owned_memes.where(id: id_list_param(:image_core_ids)).where.not(status: [ :in_queue, :processing, :removing ])
      else
        filtered_memes_needing_descriptions
      end

    configuration = ImageDescriptionProviders::Configuration.current
    provider = ImageDescriptionProviders::Factory.build(configuration)
    provider_job_options = configuration.job_options
    operation = owned_bulk_operations.create!(
      provider: provider_name(provider, configuration),
      provider_queued: provider.queued_provider?,
      total_count: images_without_descriptions.count,
      started_at: Time.current,
      filter_params: {
        selected_tag_names: params[:selected_tag_names],
        selected_path_names: params[:selected_path_names],
        has_embeddings: params[:has_embeddings]
      }.merge(multi_user? ? { scope: params[:scope] } : {})
    )

    queued_count = 0
    failed_count = 0

    images_without_descriptions.each do |image_core|
      if provider.queued_provider?
        result = provider.generate(image_core, bulk_operation: operation)
        if result.success?
          queued_count += 1
        else
          failed_count += 1
        end
      else
        begin
          attempt = image_core.start_description_generation_attempt!(
            provider: provider_name(provider, configuration),
            provider_settings: provider_job_options,
            bulk_operation: operation
          )
          image_core.update!(status: :in_queue)
          GenerateImageDescriptionJob.perform_later(image_core.id, provider_job_options, attempt.id)
          queued_count += 1
        rescue StandardError => e
          Rails.logger.error "Failed to enqueue image description job for image #{image_core.id}: #{e.class}: #{e.message}"
          attempt&.fail_with_error!(e.message)
          image_core.update(status: :failed) unless attempt
          failed_count += 1
        end
      end
    end

    notices = []
    notices << "Queued #{queued_count} images for description generation." if queued_count > 0
    notices << "No images needed description generation." if notices.empty? && failed_count == 0
    flash[:notice] = notices.join(" ")
    flash[:alert] = "Failed to queue #{failed_count} images." if failed_count > 0
    # Back to the page that asked (index with its filters, jobs page, album).
    redirect_back_or_to image_cores_path(
      selected_tag_names: params[:selected_tag_names],
      selected_path_names: params[:selected_path_names],
      has_embeddings: params[:has_embeddings],
      scope: (params[:scope] if multi_user?)
    ), status: :see_other
  end

  def bulk_refresh_vectors
    ids = owned_memes.where(id: id_list_param(:image_core_ids)).pluck(:id)
    ActiveJob.perform_all_later(ids.map { |id| RefreshImageVectorsJob.new(id, true) })
    redirect_back_or_to root_path, notice: "Refreshing search vectors for #{helpers.pluralize(ids.size, "meme")}.", status: :see_other
  end

  def bulk_destroy
    requested = id_list_param(:image_core_ids).uniq
    memes = owned_memes.where(id: requested).to_a
    memes.each(&:destroy!)
    notice = "Deleted #{helpers.pluralize(memes.size, "meme")}."
    notice += " Skipped #{requested.size - memes.size} you do not own." if memes.size < requested.size
    redirect_back_or_to root_path, notice: notice, status: :see_other
  end

  def bulk_operation_status
    operation = owned_bulk_operations.current
    return render json: { error: "No bulk operation in progress" }, status: :not_found unless operation

    render json: operation.mark_completed_if_finished!
  end

  def bulk_operation_cancel
    operation = owned_bulk_operations.current
    unless operation
      return respond_to do |format|
        format.html { redirect_back_or_to jobs_path, alert: "No bulk operation in progress.", status: :see_other }
        format.json { render json: { error: "No bulk operation in progress" }, status: :not_found }
      end
    end

    in_queue_images = operation.image_cores.where(status: ImageCore.statuses[:in_queue])
    cancelled_count = 0

    in_queue_images.each do |image_core|
      begin
        if operation.provider_queued?
          image_core.cancel_active_description_generation_attempt!

          uri = URI("http://image_to_text_generator:8000/remove_job/#{image_core.id}")
          http = Net::HTTP.new(uri.host, uri.port)
          request = Net::HTTP::Delete.new(uri.request_uri)
          request["Content-Type"] = "application/json"
          response = http.request(request)

          cancelled_count += 1 if response.is_a?(Net::HTTPSuccess)
        else
          cancelled_count += 1 if image_core.cancel_active_description_generation_attempt!
        end
      rescue => e
        Rails.logger.error "Failed to cancel job for image #{image_core.id}: #{e.message}"
      end
    end

    operation.cancel!

    respond_to do |format|
      format.html { redirect_back_or_to jobs_path, notice: "Cancelled #{cancelled_count} waiting memes.", status: :see_other }
      format.json { render json: { cancelled_count: cancelled_count } }
    end
  end

  def search
  end

  def search_items
    selected_tag_names = search_params[:selected_tag_names]
    search_params.delete(:selected_tag_names)

    @query = search_params["query"]
    @checkbox_value = search_params["checkbox_value"]
    scope = album_scoped_memes(params[:scope])
    if @checkbox_value == "0" # keyword
      @query = MemeSearchQuery.remove_stopwords(@query)
      @image_cores = MemeSearchQuery.keyword(@query, scope: scope)
    end
    if @checkbox_value == "1" # vector
      @image_cores = MemeSearchQuery.vector(@query, scope: scope)
    end

    # filter search results via selected tags
    if selected_tag_names.length > 0
      @image_cores = @image_cores.select { |item| (item.image_tags&.map { |tag| tag.tag_name&.name } & selected_tag_names).any? }
    end

    respond_to do |format|
      # resopnd to turbo
      format.turbo_stream do
        if @query.blank?
          render turbo_stream: turbo_stream.update("search_results", partial: "image_cores/no_search")
        else
          render turbo_stream: turbo_stream.update("search_results", partial: "image_cores/search_results", locals: { image_cores: @image_cores, query: @query })
        end
      end

      # Handle HTML format or other formats
      format.html do
        # Redirect or render a specific view if needed
      end

      # Optionally handle other formats like JSON
      format.json { render json: @words }
    end
  end

  # GET /image_cores
  def index
    # Get filtered image cores
    image_cores = get_filtered_image_cores(album_scoped_memes(params[:scope]))

    # Count images that need descriptions — same scope as bulk_generate_descriptions base_scope.
    # Excludes not_started images with a manually-added description, and failed images (they have
    # null descriptions too, which the old OR description IS NULL accidentally included, causing
    # them to be requeued by Generate All and immediately fail again).
    @images_without_descriptions_count = owned_memes.where(status: [ :not_started, :done ])
      .where("description IS NULL OR description = ?", "")
      .count

    @failed_images_count = owned_memes.where(status: :failed).count

    # Paginate
    @pagy, @image_cores = pagy(image_cores)
  end

  # GET /image_cores/1
  # album_id (optional): browse with the arrows inside that album instead of the whole library.
  def show
    @album = current_library_user.accessible_albums.find_by(id: params[:album_id]) if multi_user? && params[:album_id].present?
    @album = nil unless @album&.meme_album_items&.exists?(image_core_id: @image_core.id)
    @previous_meme, @next_meme = meme_neighbors
    @vector_entries = ImageVectors.new.entries(@image_core)
  end

  # POST /image_cores/1/refresh_vectors
  def refresh_vectors
    RefreshImageVectorsJob.perform_later(@image_core.id, true)
    redirect_back_or_to @image_core, notice: "Refreshing search vectors.", status: :see_other
  end

  # GET /image_cores/1/media
  # Serves the image file behind access checks. Multi-user media lives outside public/.
  def media
    root = MultiUserMode.media_root
    file = root.join(@image_core.image_path.name, @image_core.name).cleanpath
    return head :not_found unless file.to_s.start_with?(root.to_s + File::SEPARATOR) && file.realpath == file && file.file?

    mime = Marcel::MimeType.for(file)
    return head :not_found unless %w[image/jpeg image/png image/webp image/gif].include?(mime)

    response.headers["X-Content-Type-Options"] = "nosniff"
    send_file file, type: mime, disposition: params[:download].present? ? "attachment" : "inline", filename: @image_core.name
  rescue Errno::ENOENT, Errno::EACCES, Errno::ELOOP
    head :not_found
  end

  # GET /image_cores/new
  # def new
  #   @image_core = ImageCore.new
  # end

  # GET /image_cores/1/edit
  def edit
    @image_core.image_tags.build if @image_core.image_tags.empty?
  end

  # POST /image_cores or /image_cores.json
  # def create
  #   @image_core = ImageCore.new(image_core_params)

  #   respond_to do |format|
  #     if @image_core.save
  #       flash[:notice] = "Image data was successfully created."
  #       format.html { redirect_to @image_core }
  #     else
  #       flash[:alert] = @image_core.errors.full_messages[0]
  #       format.html { render :new, status: :unprocessable_entity }
  #     end
  #   end
  # end

  # PATCH/PUT /image_cores/1 or /image_cores/1.json
  def update
    image_tags = @image_core.image_tags.map { |tag| tag.id }
    image_tags.each do |tag|
      ImageTag.destroy(tag)
    end

    # check if description has changed to update status
    update_params = image_update_params
    update_description_embeddings = false
    if @image_core.description != update_params[:description]
      update_description_embeddings = true
    end

    respond_to do |format|
      if @image_core.update(update_params)
        # recompute embeddings if description has changed
        if update_description_embeddings
          @image_core.refresh_description_embeddings
        end

        flash[:notice] = "Meme succesfully updated!"
        format.html { redirect_to @image_core }
      else
        flash[:alert] = @image_core.errors.full_messages[0]
        format.html { render :edit, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /image_cores/1 or /image_cores/1.json
  def destroy
    @image_core.destroy!

    respond_to do |format|
      flash[:notice] = "Meme succesfully deleted!"
      format.html { redirect_to image_cores_path, status: :see_other }
    end
  end

  private

    def image_description_provider
      @image_description_provider ||= ImageDescriptionProviders::Factory.build
    end

    def queued_provider_for_cancel?(image_core)
      image_description_provider.queued_provider?
    end

    def provider_name(provider, configuration)
      return provider.name if provider.respond_to?(:name)

      configuration.provider
    end

    # Index filters, restricted to memes without a description.
    def filtered_memes_needing_descriptions
      image_cores = get_filtered_image_cores(owned_memes)
      # Include not_started and done images that have a blank description.
      # not_started images with a non-blank description were manually described by
      # the user (the update action sets a description without changing status), so
      # they are excluded to avoid overwriting manual descriptions.
      # Explicitly exclude in_queue/processing/removing/failed — failed images
      # were previously matched by "description IS NULL" since fail_with_error!
      # never sets the description, causing them to be silently requeued and fail again.
      base_scope = image_cores.where(status: [ :not_started, :done ])
        .where("description IS NULL OR description = ?", "")
      params[:include_failed] == "1" ? base_scope.or(image_cores.where(status: :failed)) : base_scope
    end

    # Newer and older neighbours in the order of the index page (or of the album).
    def meme_neighbors
      if @album
        scope = @album.image_cores
        newer = scope.where("image_cores.id > ?", @image_core.id).reorder("image_cores.id ASC").first
        older = scope.where("image_cores.id < ?", @image_core.id).reorder("image_cores.id DESC").first
      else
        key = [ @image_core.updated_at, @image_core.id ]
        newer = visible_memes.where("(image_cores.updated_at, image_cores.id) > (?, ?)", *key)
          .reorder("image_cores.updated_at ASC, image_cores.id ASC").first
        older = visible_memes.where("(image_cores.updated_at, image_cores.id) < (?, ?)", *key)
          .reorder("image_cores.updated_at DESC, image_cores.id DESC").first
      end
      [ newer, older ]
    end

    def get_filtered_image_cores(base, filter_params = params)
      image_cores = base.order(updated_at: :desc, id: :desc)

      selected_tag_names = list_param(filter_params[:selected_tag_names])
      image_cores = image_cores.with_selected_tag_names(selected_tag_names) if selected_tag_names.any?

      # The path filter offers (and matches) only the viewer's own directories.
      selected_path_names = list_param(filter_params[:selected_path_names])
      if selected_path_names.any?
        image_cores = image_cores.where(image_path_id: owned_image_paths.where(name: selected_path_names).select(:id))
      end

      # Filter by embeddings (only if explicitly set)
      # Note: has_embeddings checkbox defaults to checked (true) in the UI
      # Empty string means "no filter applied" (bulk button passes params[:has_embeddings] which may be nil/empty)
      # Only apply filter if value is "0" (unchecked) or "1" (checked)
      case filter_params[:has_embeddings]
      when "1" then image_cores = image_cores.where(id: ImageEmbedding.select(:image_core_id))
      when "0" then image_cores = image_cores.where.not(id: ImageEmbedding.select(:image_core_id))
      end

      image_cores
    end

    def list_param(value)
      list = value.is_a?(String) ? value.split(",") : Array(value)
      list.map { |item| item.to_s.strip }.reject(&:empty?)
    end

    # Use callbacks to share common setup or constraints between actions.
    def set_visible_image_core
      @image_core = visible_memes.find(params[:id])
    end

    # Actions that change a meme require ownership.
    def set_image_core
      @image_core = owned_memes.find(params[:id])
    end

    # Only allow a list of trusted parameters through.
    def image_core_params
      params.require(:image_core).permit(:description)
    end

    def image_update_params
      permitted_params = params.require(:image_core).permit(:description, :selected_tag_names, image_tags_attributes: [ :id, :name, :_destroy ])

      Rails.logger.debug "===== IMAGE_UPDATE_PARAMS DEBUG ====="
      Rails.logger.debug "selected_tag_names: #{permitted_params[:selected_tag_names].inspect}"

      # Convert names TagName ids
      if permitted_params[:selected_tag_names].present? && permitted_params[:selected_tag_names].length > 0
        tag_names = permitted_params[:selected_tag_names]
        tag_names = tag_names.split(",").map { |name| name.strip }.reject(&:empty?)

        if tag_names.any?
          tag_names = tag_names.map { |name| owned_tag_names.where("LOWER(name) = ?", name.downcase).first }.compact
          tag_names_hash = tag_names.map { |tag| { tag_name: tag } }

          permitted_params.delete(:image_tags_attributes)
          permitted_params[:image_tags_attributes] = tag_names_hash
        else
          permitted_params.delete(:image_tags_attributes)
          permitted_params[:image_tags_attributes] = []
        end
      else
        # No tags selected, clear all tags
        permitted_params.delete(:image_tags_attributes)
        permitted_params[:image_tags_attributes] = []
      end

      permitted_params.delete(:selected_tag_names)
      permitted_params
    end

    def callback_data
      params.fetch(:data, {})
    end

    def verified_callback_attempt
      data = callback_data
      ImageDescriptionGenerationAttempt.find_verified_callback_attempt(
        attempt_id: data[:attempt_id],
        image_core_id: data[:image_core_id],
        callback_token: data[:callback_token]
      )
    end

  def search_params
    permitted_params = params.permit([ :query, :checkbox_value, :authenticity_token, :source, :controller, :action, :selected_tag_names, search_tags: [ :tag ] ])
    permitted_params.delete(:search_tags)
    selected_tag_names = (permitted_params[:selected_tag_names] || "").split(",").map { |tag| tag.strip }
    permitted_params.delete(:selected_tag_names)
    permitted_params[:selected_tag_names] = selected_tag_names
    permitted_params
  end
end
