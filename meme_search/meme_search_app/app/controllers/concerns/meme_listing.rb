# The meme grids (main view and the album "Add memes" picker): advanced filters
# (tags, paths, embeddings) plus an optional keyword or vector search.
#
# Params: q (search text), mode ("vector" for vector search, keyword otherwise),
# selected_tag_names, selected_path_names, has_embeddings ("1" or "0").
module MemeListing
  extend ActiveSupport::Concern

  # Search results are ranked, so they are capped and paginated in memory.
  SEARCH_LIMIT = 200

  private

  # Returns [pagy, memes] for one page of the grid built on base.
  # order: listing order without a search (search results come ranked).
  def list_memes(base, order: { updated_at: :desc, id: :desc }, **pagy_options)
    memes = filter_memes(base)
    query = params[:q].to_s.strip
    return pagy(memes.order(order), **pagy_options) if query.empty?

    # Search a plain relation: the tag filter's DISTINCT select does not combine with ranking.
    scope = ImageCore.where(id: memes.reselect(:id))
    results =
      if params[:mode] == "vector"
        MemeSearchQuery.vector(query, limit: SEARCH_LIMIT, scope: scope)
      else
        MemeSearchQuery.keyword(MemeSearchQuery.remove_stopwords(query), limit: SEARCH_LIMIT, scope: scope).to_a
      end
    pagy_array(results, **pagy_options)
  end

  def filter_memes(base, filter_params = params)
    image_cores = base

    selected_tag_names = list_param(filter_params[:selected_tag_names])
    image_cores = image_cores.with_selected_tag_names(selected_tag_names) if selected_tag_names.any?

    # The path filter offers (and matches) only the viewer's own directories.
    selected_path_names = list_param(filter_params[:selected_path_names])
    if selected_path_names.any?
      image_cores = image_cores.where(image_path_id: owned_image_paths.where(name: selected_path_names).select(:id))
    end

    # Embeddings filter only when explicitly set: "1" with embeddings, "0" without.
    case filter_params[:has_embeddings]
    when "1" then image_cores = image_cores.where(id: ImageEmbedding.select(:image_core_id))
    when "0" then image_cores = image_cores.where.not(id: ImageEmbedding.select(:image_core_id))
    end

    image_cores
  end

  def list_param(value)
    list = value.is_a?(String) ? value.split(",") : Array(value)
    list.map { |item| item.to_s.strip }.reject(&:empty?)
  end
end
