class CreateSearchRankingDocuments < ActiveRecord::Migration[8.0]
  def change
    create_table :search_ranking_documents do |t|
      t.references :image_core, null: false, foreign_key: { on_delete: :cascade }
      t.string :channel_key, null: false
      t.string :input, null: false
      t.string :fingerprint, null: false
      t.text :source_description
      t.vector :embedding
      t.binary :token_vectors
      t.timestamps
      t.index [:channel_key, :image_core_id]
    end
  end
end
