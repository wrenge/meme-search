require "uri"

class LibraryUser < ApplicationRecord
  normalizes :email, with: ->(email) { email.strip.downcase }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  enum :role, { readonly: "readonly", upload: "upload", admin: "admin" }, validate: true, prefix: true
  has_many :image_paths
  has_many :image_cores, through: :image_paths
  has_many :meme_albums
  has_many :meme_album_shares
  before_update :invalidate_sessions, if: :will_save_change_to_enabled?

  def can_upload?
    role_upload? || admin?
  end

  def admin?
    role_admin?
  end

  def accessible_albums
    MemeAlbum.where(library_user_id: id).or(MemeAlbum.where(id: meme_album_shares.select(:meme_album_id)))
  end

  def accessible_memes
    ImageCore.where(image_path_id: image_paths.select(:id)).or(album_memes(include_shared: true))
  end

  def album_memes(include_shared: false)
    albums = include_shared ? accessible_albums : meme_albums
    items = MemeAlbumItem.where(meme_album_id: albums.select(:id))
    ImageCore.where(id: items.select(:image_core_id))
  end

  private

  def invalidate_sessions
    self.session_version += 1
  end
end
