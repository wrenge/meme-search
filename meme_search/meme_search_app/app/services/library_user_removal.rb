# Deletes a library user and either hands their content to another user or deletes it.
#
# Transfer: image paths, albums, tags and bulk operations move to the recipient. Tags whose
# name the recipient already uses are merged into the recipient's tag.
# Delete: the user's image paths (and so their memes), albums and tags are destroyed, and the
# app-managed upload directory (direct-uploads/library-<id>) is removed from disk. Directories
# an administrator mounted and assigned stay on disk.
class LibraryUserRemoval
  Error = Class.new(StandardError)

  def initialize(user, transfer_to: nil)
    @user = user
    @recipient = transfer_to
  end

  def call
    validate!
    LibraryUser.transaction do
      @user.lock!
      @recipient ? transfer! : purge!
      @user.destroy!
    end
    remove_upload_directory unless @recipient
  end

  private

  def validate!
    return unless @recipient

    raise Error, "Choose another user to receive the content." if @recipient == @user
    raise Error, "The receiving user must be enabled and allowed to upload." unless @recipient.enabled? && @recipient.can_upload?
  end

  def transfer!
    @user.image_paths.update_all(library_user_id: @recipient.id)

    owned_album_ids = @user.meme_albums.select(:id)
    MemeAlbumShare.where(meme_album_id: owned_album_ids, library_user_id: @recipient.id).delete_all
    @user.meme_albums.update_all(library_user_id: @recipient.id)
    @user.meme_album_shares.delete_all

    @user.tag_names.find_each { |tag| transfer_tag!(tag) }
    @user.image_description_bulk_operations.update_all(library_user_id: @recipient.id)
  end

  def transfer_tag!(tag)
    existing = @recipient.tag_names.find_by(name: tag.name)
    return tag.update_columns(library_user_id: @recipient.id) unless existing

    already_tagged = ImageTag.where(tag_name_id: existing.id).select(:image_core_id)
    ImageTag.where(tag_name_id: tag.id, image_core_id: already_tagged).delete_all
    ImageTag.where(tag_name_id: tag.id).update_all(tag_name_id: existing.id)
    tag.delete
  end

  def purge!
    @user.meme_album_shares.delete_all
    @user.meme_albums.destroy_all
    @user.image_paths.destroy_all
    @user.tag_names.destroy_all
    @user.image_description_bulk_operations.destroy_all
  end

  def remove_upload_directory
    root = MultiUserMode.media_root
    directory = root.join(ImagePath.library_upload_directory_name(@user))
    return unless directory.directory? && directory.realpath == directory
    return unless directory.to_s.start_with?(root.join("direct-uploads").to_s + File::SEPARATOR)

    FileUtils.rm_rf(directory)
  rescue SystemCallError => error
    Rails.logger.error "[LibraryUserRemoval] Could not remove the upload directory of user #{@user.id}: #{error.message}"
  end
end
