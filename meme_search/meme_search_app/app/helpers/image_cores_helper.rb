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
end
