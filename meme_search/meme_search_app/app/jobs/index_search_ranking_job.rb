# frozen_string_literal: true

class IndexSearchRankingJob < ApplicationJob
  queue_as :default

  retry_on SearchRanking::Inference::Error, wait: :polynomially_longer, attempts: 4

  def perform(image_core_id)
    image = ImageCore.find_by(id: image_core_id)
    SearchRanking::Indexer.new.call(image) if image
  end
end
