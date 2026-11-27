module MemeSearchQuery
  def self.remove_stopwords(input_string)
    stopwords = %w[a i me my myself we our ours ourselves you your yours yourself yourselves he him his himself she her hers herself it its itself they them their theirs themselves what which who whom this that these those am is are was were be been being have has had having do does did doing a an the and but if or as until while of at by for with above below to from up down in out on off over under how all any both each few more most other some such no nor not only own same so than too very s]

    words = input_string.split
    filtered_words = words.reject { |word| stopwords.include?(word.downcase) }

    filtered_words.join(" ")
  end

  def self.keyword(query, limit: 10, scope: ImageCore.all)
    scope.search_any_word(query).limit(limit)
  end

  def self.vector(query, limit: 10, scope: nil)
    embeddings = scope ? ImageEmbedding.where(image_core_id: scope.select(:id)) : ImageEmbedding.all
    return [] unless embeddings.exists?

    query_embedding = ImageEmbedding.new(snippet: query)
    query_embedding.compute_embedding
    neighbors = embeddings.nearest_neighbors(:embedding, query_embedding.embedding, distance: "cosine")
    ids = neighbors.limit(limit).pluck(:image_core_id).uniq
    (scope || ImageCore).find(ids)
  end
end
