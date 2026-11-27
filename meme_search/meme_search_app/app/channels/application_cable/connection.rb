module ApplicationCable
  class Connection < ActionCable::Connection::Base
    def connect
      reject_unauthorized_connection if MultiUserMode.enabled? || MultiUserMode.previous_installation?
    end
  end
end
