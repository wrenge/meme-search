require "uri"

class LibraryUser < ApplicationRecord
  normalizes :email, with: ->(email) { email.strip.downcase }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  enum :role, { readonly: "readonly", upload: "upload", admin: "admin" }, validate: true
  has_many :image_paths
  has_many :image_cores, through: :image_paths
  has_many :meme_albums
  has_many :meme_album_shares
  before_update :invalidate_sessions, if: :will_save_change_to_enabled?

  def can_upload?
    upload? || admin?
  end

  def accessible_albums
    MemeAlbum.where(library_user_id: id).or(MemeAlbum.where(id: meme_album_shares.select(:meme_album_id)))
  end

  def accessible_memes
    shared_items = MemeAlbumItem.where(meme_album_id: accessible_albums.select(:id))
    ImageCore.where(image_path_id: image_paths.select(:id)).or(ImageCore.where(id: shared_items.select(:image_core_id)))
  end

  private

  def invalidate_sessions
    self.session_version += 1
  end
end
