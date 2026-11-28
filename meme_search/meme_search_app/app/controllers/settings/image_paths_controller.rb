module Settings
  class ImagePathsController < ApplicationController
    # Registering a directory grants access to server files, so only admins add or change paths.
    before_action :require_upload_access
    before_action :require_admin_access, only: %i[ new create edit update ]
    before_action :set_image_path, only: %i[ show edit update destroy rescan ]
    helper_method :path_owner_options

    # GET /settings/image_paths
    def index
      @image_paths = manageable_image_paths.includes(:library_user).order(updated_at: :desc)
      @pagy, @image_paths = pagy(@image_paths)
    end

    # GET /settings/image_paths/1
    def show
    end

    # GET /settings/image_paths/new
    def new
      @image_path = ImagePath.new
    end

    # GET /settings/image_paths/1/edit
    def edit
    end

    # POST /settings/image_paths
    def create
      @image_path = ImagePath.new(image_path_params)
      @image_path.library_user ||= current_library_user if multi_user?
      respond_to do |format|
        if @image_path.save
          # Trigger immediate first scan if auto-scan is enabled
          if @image_path.auto_scan_enabled?
            begin
              @image_path.scan_and_update!
            rescue => e
              Rails.logger.error "[ImagePath] Immediate scan failed: #{e.message}"
              # Don't fail the creation, just log the error
            end
          end
          flash[:notice] = "Directory path successfully created!"
          format.html { redirect_to [ :settings, @image_path ] }
        else
          flash[:alert] = "Invalid directory path!"
          format.html { render :new, status: :unprocessable_entity }
        end
      end
    end

    # PATCH/PUT /settings/image_paths/1
    def update
      respond_to do |format|
        if @image_path.update(image_path_params)
          flash[:notice] = "Directory path succesfully updated!"
          format.html { redirect_to [ :settings, @image_path ] }
        else
          flash[:alert] = "Invalid directory path!"
          format.html { render :edit, status: :unprocessable_entity }
        end
      end
    end

    # DELETE /settings/image_paths/1
    def destroy
      @image_path.destroy!

      respond_to do |format|
        flash[:notice] = "Directory path successfully deleted!"
        format.html { redirect_to [ :settings, :image_paths ], status: :see_other }
      end
    end

    # POST /settings/image_paths/1/rescan
    def rescan
      # Use scan_and_update! to properly track scan status and errors
      begin
        result = @image_path.scan_and_update!

        # Build detailed flash message based on what changed
        message = if result[:added].zero? && result[:removed].zero?
          "No changes detected in directory."
        elsif result[:removed].zero?
          "Added #{result[:added]} new #{'image'.pluralize(result[:added])}."
        elsif result[:added].zero?
          "Removed #{result[:removed]} orphaned #{'record'.pluralize(result[:removed])}."
        else
          "Added #{result[:added]} new #{'image'.pluralize(result[:added])}, removed #{result[:removed]} orphaned #{'record'.pluralize(result[:removed])}."
        end

        flash[:notice] = message
      rescue => e
        flash[:alert] = "Scan failed: #{e.message}"
      end

      respond_to do |format|
        format.html { redirect_to [ :settings, :image_paths ], status: :see_other }
      end
    end

    private
      # Use callbacks to share common setup or constraints between actions.
      def set_image_path
        @image_path = manageable_image_paths.find(params[:id])
      end

      def manageable_image_paths
        admin_allowed? ? ImagePath : owned_image_paths
      end

      def path_owner_options
        LibraryUser.order(:email).select(&:can_upload?).map { |user| [ user.email, user.id ] }
      end

      # Only allow a list of trusted parameters through.
      def image_path_params
        permitted = params.require(:image_path).permit(:name, :scan_frequency_minutes, :library_user_id)
        if multi_user?
          owner_id = permitted[:library_user_id]
          permitted.delete(:library_user_id) unless owner_id.present? && path_owner_options.any? { |_email, id| id.to_s == owner_id.to_s }
        else
          permitted.delete(:library_user_id)
        end
        permitted
      end
  end
end
