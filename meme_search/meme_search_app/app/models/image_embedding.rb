class ImageEmbedding < ApplicationRecord
  belongs_to :image_core

  validates :snippet, presence: true
  validates_length_of :embedding, maximum: -> { $embedding_dimensions || ENV.fetch("EMBEDDING_DIMENSIONS", 384).to_i }, allow_blank: true
  has_neighbors :embedding
  before_save :compute_embedding, if: -> { embedding.nil? }

  def get_neighbors(limit = 10)
    nearest_neighbors(:embedding, distance: "cosine").first(limit)
  end

  def compute_embedding
    self.embedding = $embedding_model.call(self.snippet)
  end
end
