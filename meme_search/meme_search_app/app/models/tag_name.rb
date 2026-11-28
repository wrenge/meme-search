class TagName < ApplicationRecord
  belongs_to :library_user, optional: true
  validates :name, presence: true, uniqueness: { scope: :library_user_id }
  validates :color, presence: true
  validates_length_of :name, minimum: 1, maximum: 20, allow_blank: false
  has_many :image_tags, dependent: :destroy
end
