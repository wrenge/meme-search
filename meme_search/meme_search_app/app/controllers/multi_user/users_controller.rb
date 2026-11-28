module MultiUser
  class UsersController < BaseController
    before_action :require_admin_access
    before_action :find_other_user, only: [ :update, :destroy ]

    def index
      @users = LibraryUser.order(:email)
      @meme_counts = ImageCore.joins(:image_path).group("image_paths.library_user_id").count
    end

    def show
      @user = LibraryUser.find(params[:id])
      @image_paths = @user.image_paths.order(:name)
      @meme_count = @user.image_cores.count
      @tag_count = @user.tag_names.count
      @albums = @user.meme_albums.order(:name)
      @shared_albums = MemeAlbum.where(id: @user.meme_album_shares.select(:meme_album_id)).includes(:library_user).order(:name)
      @transfer_candidates = LibraryUser.where(enabled: true).where.not(id: @user.id).select(&:can_upload?).sort_by(&:email)
    end

    def create
      user = LibraryUser.new(params.expect(library_user: [ :email, :role ]))
      if user.save
        redirect_to library_user_path(user), notice: "Email approved.", status: :see_other
      else
        redirect_to library_users_path, alert: user.errors.full_messages.to_sentence, status: :see_other
      end
    end

    def update
      @user.update!(params.expect(library_user: [ :role, :enabled ]))
      redirect_to library_user_path(@user), notice: "User updated.", status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_to library_user_path(@user), alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end

    def destroy
      recipient = case params[:content]
      when "transfer" then LibraryUser.find_by(id: params[:transfer_to_id])
      when "delete"
        unless params[:confirm_email].to_s.strip.downcase == @user.email
          return redirect_to library_user_path(@user), alert: "Type the user's email to confirm deleting their content.", status: :see_other
        end
      else
        return redirect_to library_user_path(@user), alert: "Choose what happens to the user's content.", status: :see_other
      end
      if params[:content] == "transfer" && !recipient
        return redirect_to library_user_path(@user), alert: "Choose a user to receive the content.", status: :see_other
      end

      LibraryUserRemoval.new(@user, transfer_to: recipient).call
      redirect_to library_users_path, notice: "#{@user.email} was removed.", status: :see_other
    rescue LibraryUserRemoval::Error => error
      redirect_to library_user_path(@user), alert: error.message, status: :see_other
    end

    private

    # Admins cannot change or remove their own account, so one admin always remains.
    def find_other_user
      @user = LibraryUser.find(params[:id])
      head :forbidden if @user == current_library_user
    end
  end
end
