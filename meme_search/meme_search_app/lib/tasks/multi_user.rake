namespace :multi_user do
  desc "Approve the first account and transfer existing directories to its library"
  task bootstrap: :environment do
    abort "Set MEME_SEARCH_MULTI_USER=true and mount the private media volume first." unless MultiUserMode.enabled?
    email = ENV["EMAIL"].presence || ENV["MEME_SEARCH_BOOTSTRAP_EMAIL"]
    abort "Set MEME_SEARCH_BOOTSTRAP_EMAIL (or EMAIL) to the initial administrator's verified email." if email.blank?

    root = MultiUserMode.media_root
    LibraryUser.transaction do
      # Serialize bootstrap and validate mounted legacy directories before assigning ownership.
      LibraryUser.connection.execute("LOCK TABLE library_users, image_paths, tag_names IN EXCLUSIVE MODE")
      paths = ImagePath.where(library_user_id: nil)
      if (first_user = LibraryUser.order(:id).first)
        abort "The bootstrap email does not match the first library user." unless LibraryUser.find_by(email: email) == first_user
        abort "Unowned image directories remain after the initial bootstrap." if paths.exists?

        puts "The first library user is already configured."
        next
      end

      paths.find_each do |path|
        directory = root.join(path.name).cleanpath
        unless directory.to_s.start_with?(root.to_s + File::SEPARATOR) && directory.directory? && directory.realpath == directory
          abort "Invalid private media directory for ImagePath #{path.id}."
        end
      end

      owner = LibraryUser.create!(email: email, role: "admin")
      assigned = paths.update_all(library_user_id: owner.id)
      TagName.where(library_user_id: nil).update_all(library_user_id: owner.id)
      puts "Approved the first admin and assigned #{assigned} existing image directories."
    end
  rescue ActiveRecord::RecordInvalid, ArgumentError, SystemCallError => error
    abort "Multi-user setup failed: #{error.message}"
  end
end
