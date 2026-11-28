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
    return [] if limit.zero?

    SearchRanking::Engine.new.call(query, limit: limit, scope: scope || ImageCore.all)
  end
end
