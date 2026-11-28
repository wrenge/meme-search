class ImageDescriptionChannel < ApplicationCable::Channel
  def subscribed
    # Multi-user connections only receive updates for memes their user owns.
    stream_from ImageCore.stream_name("image_description_channel", library_user&.id)
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end
end
