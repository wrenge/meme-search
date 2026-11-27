module MultiUser
  class AlbumsController < BaseController
    before_action :require_upload, except: :show
    before_action :find_accessible_album, only: [:show, :add_item, :remove_item]
    before_action :find_owned_album, only: [:destroy, :share, :unshare]

    def show
      @memes = @album.image_cores.order(id: :desc)
      @owned_memes = library_user.image_cores.order(:name) if @album.writable_by?(library_user)
    end

    def create
      album = library_user.meme_albums.create!(params.expect(meme_album: [:name]))
      redirect_to album_path(album), status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_to library_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end

    def destroy
      @album.destroy!
      redirect_to library_path, status: :see_other
    end

    def add_item
      @album.with_lock do
        return head :forbidden unless @album.writable_by?(library_user)

        meme = library_user.image_cores.find(params[:image_core_id])
        @album.meme_album_items.create_or_find_by!(image_core: meme)
      end
      redirect_to album_path(@album), status: :see_other
    end

    def remove_item
      @album.with_lock do
        return head :forbidden unless @album.writable_by?(library_user)

        @album.meme_album_items.find_by!(image_core_id: params[:image_core_id]).destroy!
      end
      redirect_to album_path(@album), status: :see_other
    end

    def share
      recipient = LibraryUser.find_by(email: params.expect(:email), enabled: true)
      permission = params.expect(:permission)
      if !recipient || recipient == library_user || !MemeAlbumShare.permissions.key?(permission)
        return redirect_to album_path(@album), alert: "Choose an approved user's email and RO or RW access.", status: :see_other
      end

      @album.with_lock do
        grant = @album.meme_album_shares.find_or_initialize_by(library_user: recipient)
        grant.update!(permission: permission)
      end
      redirect_to album_path(@album), notice: "Album access updated.", status: :see_other
    end

    def unshare
      @album.with_lock { @album.meme_album_shares.find_by!(library_user_id: params[:library_user_id]).destroy! }
      redirect_to album_path(@album), status: :see_other
    end

    private

    def find_accessible_album
      @album = library_user.accessible_albums.find(params[:id])
    end

    def find_owned_album
      @album = library_user.meme_albums.find(params[:id])
    end

  end
end
