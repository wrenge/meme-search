class MemeAlbum < ApplicationRecord
  belongs_to :library_user
  has_many :meme_album_items
  has_many :image_cores, through: :meme_album_items
  has_many :meme_album_shares
  validates :name, presence: true, length: { maximum: 100 }

  def writable_by?(user)
    user.can_upload? && (library_user_id == user.id || meme_album_shares.exists?(library_user: user, permission: "rw"))
  end
end
