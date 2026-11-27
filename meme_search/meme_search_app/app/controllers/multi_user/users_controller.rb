module MultiUser
  class UsersController < BaseController
    before_action :require_admin

    def index
      @users = LibraryUser.order(:email)
    end

    def create
      user = LibraryUser.new(params.expect(library_user: [:email, :role]))
      if user.save
        redirect_to library_users_path, notice: "Email approved.", status: :see_other
      else
        redirect_to library_users_path, alert: user.errors.full_messages.to_sentence, status: :see_other
      end
    end

    def update
      user = LibraryUser.find(params[:id])
      return head :forbidden if user == library_user

      user.update!(params.expect(library_user: [:role, :enabled]))
      redirect_to library_users_path, notice: "User updated.", status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_to library_users_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end
  end
end
