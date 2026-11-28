# frozen_string_literal: true

class RefreshImageVectorsJob < ApplicationJob
  queue_as :default

  retry_on SearchRanking::Inference::Error, wait: :polynomially_longer, attempts: 4

  def perform(image_core_id, force = false)
    image = ImageCore.find_by(id: image_core_id)
    ImageVectors.new.refresh(image, force: force) if image
  end
end
