class MemeAlbumItem < ApplicationRecord
  belongs_to :meme_album
  belongs_to :image_core
end
