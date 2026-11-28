# frozen_string_literal: true

module SearchRanking
  module SnippetIndex
    def self.prepare!(dimensions:, vector_name:)
      ImageEmbedding.with_connection do |connection|
        next unless connection.data_source_exists?("image_embeddings")

        current_dimensions = embedding_dimensions(connection)
        next if current_dimensions == dimensions || current_dimensions.nil?

        connection.transaction do
          connection.execute("LOCK TABLE image_embeddings IN ACCESS EXCLUSIVE MODE")
          current_dimensions = embedding_dimensions(connection)
          next if current_dimensions == dimensions

          if vector_name
            if connection.select_value("SELECT EXISTS (SELECT 1 FROM image_embeddings WHERE embedding IS NOT NULL)")
              raise ArgumentError, "Vector #{vector_name} is configured for #{dimensions} dimensions, " \
                "but image_embeddings contains #{current_dimensions}-dimensional vectors"
            end
          else
            connection.execute("DELETE FROM image_embeddings")
            Rails.logger.info "[EmbeddingSync] Cleared old snippet vectors. Regenerate them from the UI."
          end
          connection.execute("ALTER TABLE image_embeddings ALTER COLUMN embedding TYPE vector(#{Integer(dimensions)})")
        end
      end
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished => e
      Rails.logger.warn "Could not validate embedding dimensions against DB: #{e.message}"
    end

    def self.embedding_dimensions(connection)
      connection.columns("image_embeddings").find { |column| column.name == "embedding" }&.limit
    end
    private_class_method :embedding_dimensions
  end
end
