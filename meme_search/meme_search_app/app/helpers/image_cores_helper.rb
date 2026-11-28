module ImageCoresHelper
  def absolute_image_path(image_core)
    image_name = image_core.name
    # Multi-user media is private and is served through the access-checked media action.
    return [ media_image_core_path(image_core), image_name ] if MultiUserMode.enabled?

    image_path = image_core.image_path.name
    meme_dir = image_path.split("/")[-1]
    full_path = "/memes/" + meme_dir + "/" + image_name
    absolute_path = "#{request.protocol}#{request.host_with_port}/#{full_path}"
    return absolute_path, image_name
  end

  # Names chosen in an advanced search filter (array or comma list param).
  def selected_filter_names(key)
    Array(params[key]).flat_map { |value| value.to_s.split(",") }.map(&:strip).reject(&:empty?)
  end

  # Whether any search vector kind is configured (offers "Refresh vectors").
  def search_vectors_enabled?
    return @search_vectors_enabled if defined?(@search_vectors_enabled)

    @search_vectors_enabled = ImageVectors.new.any?
  end
end
