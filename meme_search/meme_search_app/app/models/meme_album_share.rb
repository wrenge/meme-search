class MemeAlbumShare < ApplicationRecord
  belongs_to :meme_album
  belongs_to :library_user
  enum :permission, { ro: "ro", rw: "rw" }, validate: true
end
