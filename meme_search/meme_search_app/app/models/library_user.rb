require "uri"

class LibraryUser < ApplicationRecord
  SESSION_TTL = 12.hours

  normalizes :email, with: ->(email) { email.strip.downcase }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  enum :role, { readonly: "readonly", upload: "upload", admin: "admin" }, validate: true, prefix: true
  has_many :image_paths
  has_many :image_cores, through: :image_paths
  has_many :tag_names
  has_many :meme_albums
  has_many :meme_album_shares
  has_many :image_description_bulk_operations
  before_update :invalidate_sessions, if: :will_save_change_to_enabled?

  # Resolves the signed-in user from a Rails session hash (controller session or decrypted cookie).
  def self.from_session(session)
    return if session.blank?
    return unless session["library_user_id"] && session["library_expires_at"].to_i > Time.current.to_i

    find_by(id: session["library_user_id"], enabled: true, session_version: session["library_session_version"])
  end

  def sign_in_session
    {
      library_user_id: id,
      library_session_version: session_version,
      library_expires_at: SESSION_TTL.from_now.to_i
    }
  end

  def can_upload?
    role_upload? || admin?
  end

  def admin?
    role_admin?
  end

  def bot_upload_account?
    ENV["MEME_SEARCH_BOT_UPLOAD_EMAIL"].present? && email == ENV["MEME_SEARCH_BOT_UPLOAD_EMAIL"].strip.downcase
  end

  def accessible_albums
    MemeAlbum.where(library_user_id: id).or(MemeAlbum.where(id: meme_album_shares.select(:meme_album_id)))
  end

  def accessible_memes
    ImageCore.where(image_path_id: image_paths.select(:id)).or(album_memes(include_shared: true))
  end

  # Albums this user may add memes to or remove memes from.
  def writable_albums
    return MemeAlbum.none unless can_upload?

    MemeAlbum.where(library_user_id: id).or(MemeAlbum.where(id: meme_album_shares.rw.select(:meme_album_id)))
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
