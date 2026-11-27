module MultiUserMode
  def self.enabled?
    ENV["MEME_SEARCH_MULTI_USER"] == "true"
  end

  def self.previous_installation?
    LibraryUser.table_exists? && LibraryUser.exists?
  end

  def self.media_root
    return Rails.root.join("public", "memes") unless enabled?

    root = Pathname.new(ENV.fetch("MEME_SEARCH_MEDIA_ROOT", Rails.root.join("storage", "memes").to_s)).expand_path
    public_root = Rails.root.join("public").realpath
    resolved_root = root.realpath
    if resolved_root == public_root || resolved_root.to_s.start_with?(public_root.to_s + File::SEPARATOR)
      raise ArgumentError, "Multi-user media must be stored outside Rails public/"
    end

    resolved_root
  end
end
