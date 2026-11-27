module MultiUser
  class SessionsController < BaseController
    skip_before_action :require_library_user

    def show
      redirect_to library_path if library_user
    end

    def create
      state = SecureRandom.urlsafe_base64(32)
      nonce = SecureRandom.urlsafe_base64(32)
      verifier = SecureRandom.urlsafe_base64(48)
      session[:oauth_login] = { "state" => state, "nonce" => nonce, "verifier" => verifier, "started_at" => Time.current.to_i }
      redirect_to OidcLogin.new.authorization_url(state: state, nonce: nonce, verifier: verifier), allow_other_host: true
    rescue KeyError, OidcLogin::Error, URI::InvalidURIError
      redirect_to sign_in_path, alert: "OIDC sign-in is unavailable."
    end

    def callback
      flow = session.delete(:oauth_login)
      valid = flow && flow.fetch("started_at") > 10.minutes.ago.to_i &&
        params[:state].is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(flow.fetch("state"), params[:state]) &&
        params[:code].is_a?(String) && params[:code].present?
      return deny_sign_in unless valid

      email = OidcLogin.new.email(code: params[:code], nonce: flow.fetch("nonce"), verifier: flow.fetch("verifier"))
      user = LibraryUser.find_by(email: email, enabled: true)
      return deny_sign_in unless user

      reset_session
      session[:library_user_id] = user.id
      session[:library_session_version] = user.session_version
      session[:library_expires_at] = 12.hours.from_now.to_i
      redirect_to library_path
    rescue KeyError, OidcLogin::Error, URI::InvalidURIError
      deny_sign_in
    end

    def destroy
      reset_session
      redirect_to sign_in_path, status: :see_other
    end

    private

    def deny_sign_in
      redirect_to sign_in_path, alert: "Sign-in denied. Ask an administrator to approve your sign-in email."
    end
  end
end
