namespace :multi_user do
  desc "Approve the first account and transfer existing directories to its library"
  task bootstrap: :environment do
    abort "Set MEME_SEARCH_MULTI_USER=true and mount the private media volume first." unless MultiUserMode.enabled?
    email = ENV["EMAIL"]
    abort "Set EMAIL to the initial administrator's verified email." if email.blank?

    root = MultiUserMode.media_root
    LibraryUser.transaction do
      # Serialize bootstrap and validate mounted legacy directories before assigning ownership.
      LibraryUser.connection.execute("LOCK TABLE library_users IN EXCLUSIVE MODE")
      abort "A library user already exists." if LibraryUser.exists?

      paths = ImagePath.where(library_user_id: nil)
      paths.each do |path|
        directory = root.join(path.name).cleanpath
        unless directory.to_s.start_with?(root.to_s + File::SEPARATOR) && directory.directory? && directory.realpath == directory
          abort "Invalid private media directory for ImagePath #{path.id}."
        end
      end

      owner = LibraryUser.create!(email: email, role: "admin")
      paths.update_all(library_user_id: owner.id)
      puts "Approved the first admin and assigned the existing library."
    end
  rescue ActiveRecord::RecordInvalid, ArgumentError, SystemCallError => error
    abort "Multi-user setup failed: #{error.message}"
  end
end
