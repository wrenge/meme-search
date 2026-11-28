module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :library_user

    def connect
      if MultiUserMode.enabled?
        session = cookies.encrypted[Rails.application.config.session_options[:key]]
        self.library_user = LibraryUser.from_session(session) || reject_unauthorized_connection
      elsif MultiUserMode.previous_installation?
        reject_unauthorized_connection
      end
    end
  end
end
