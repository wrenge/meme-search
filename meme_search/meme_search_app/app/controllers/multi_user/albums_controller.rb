module MultiUser
  class AlbumsController < BaseController
    PICKER_PAGE_SIZE = 48

    before_action :require_upload_access, except: [ :index, :show ]
    before_action :find_accessible_album, only: [ :show, :picker, :remove_items ]
    before_action :find_owned_album, only: [ :destroy, :share, :unshare ]

    def index
      @albums = current_library_user.accessible_albums.includes(:library_user).order(:name)
    end

    def show
      @memes = @album.image_cores.includes(:image_path, image_tags: :tag_name).order(id: :desc)
      @writable = @album.writable_by?(current_library_user)
      @owner = @album.library_user_id == current_library_user.id
      return unless @owner && upload_allowed?

      @shares = @album.meme_album_shares.includes(:library_user).order(:id)
      @share_candidates = LibraryUser.where(enabled: true).where.not(id: current_library_user.id)
        .where.not(id: @album.meme_album_shares.select(:library_user_id)).order(:email)
    end

    # Turbo frame: the viewer's memes that are not in the album yet, for the "Add memes" window.
    def picker
      return head :forbidden unless @album.writable_by?(current_library_user)

      memes = current_library_user.image_cores.where.not(id: @album.meme_album_items.select(:image_core_id))
      @query = params[:q].to_s.strip
      if @query.present?
        pattern = "%#{ImageCore.sanitize_sql_like(@query)}%"
        memes = memes.where("image_cores.name ILIKE :pattern OR image_cores.description ILIKE :pattern", pattern: pattern)
      end
      @pagy, @memes = pagy(memes.includes(:image_path).order(updated_at: :desc, id: :desc), limit: PICKER_PAGE_SIZE)
    end

    def create
      album = current_library_user.meme_albums.create!(params.expect(meme_album: [ :name ]))
      redirect_to album_path(album), status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_to albums_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end

    def destroy
      @album.destroy!
      redirect_to albums_path, notice: "Album deleted.", status: :see_other
    end

    # Adds the viewer's memes to one or more writable albums, optionally creating a new album.
    def add_items
      memes = current_library_user.image_cores.where(id: id_list_param(:image_core_ids)).to_a
      albums = current_library_user.writable_albums.where(id: id_list_param(:album_ids)).to_a
      new_album_name = params[:new_album_name].to_s.strip
      albums << current_library_user.meme_albums.create!(name: new_album_name) if memes.any? && new_album_name.present?
      if memes.empty? || albums.empty?
        return redirect_back_or_to root_path, alert: "Choose at least one of your memes and one album.", status: :see_other
      end

      albums.each do |album|
        album.with_lock do
          memes.each { |meme| album.meme_album_items.create_or_find_by!(image_core: meme) }
        end
      end
      names = albums.map(&:name).to_sentence
      redirect_back_or_to root_path, notice: "Added #{helpers.pluralize(memes.size, "meme")} to #{names}.", status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_back_or_to root_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end

    def remove_items
      removed = @album.with_lock do
        return head :forbidden unless @album.writable_by?(current_library_user)

        @album.meme_album_items.where(image_core_id: id_list_param(:image_core_ids)).destroy_all.size
      end
      redirect_to album_path(@album), notice: "Removed #{helpers.pluralize(removed, "meme")} from the album.", status: :see_other
    end

    # Grants or changes access. The recipient is chosen by id (share window) or email.
    def share
      recipient = LibraryUser.where(enabled: true)
        .find_by(params[:library_user_id].present? ? { id: params[:library_user_id] } : { email: params[:email].to_s.strip.downcase })
      permission = params[:permission].to_s
      if !recipient || recipient == current_library_user || !MemeAlbumShare.permissions.key?(permission)
        return redirect_to album_path(@album), alert: "Choose an approved user and RO or RW access.", status: :see_other
      end

      @album.with_lock do
        grant = @album.meme_album_shares.find_or_initialize_by(library_user: recipient)
        grant.update!(permission: permission)
      end
      redirect_to album_path(@album), notice: "Album access updated.", status: :see_other
    end

    def unshare
      @album.with_lock { @album.meme_album_shares.find_by!(library_user_id: params[:library_user_id]).destroy! }
      redirect_to album_path(@album), notice: "Access revoked.", status: :see_other
    end

    private

    def find_accessible_album
      @album = current_library_user.accessible_albums.find(params[:id])
    end

    def find_owned_album
      @album = current_library_user.meme_albums.find(params[:id])
    end
  end
end
