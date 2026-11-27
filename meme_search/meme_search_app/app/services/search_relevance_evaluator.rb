require "yaml"

class SearchRelevanceEvaluator
  def initialize(dataset:, limit:)
    @limit = Integer(limit, 10)
    raise ArgumentError, "K must be a positive integer" unless @limit.positive?

    data = YAML.safe_load_file(dataset)
    unless data.is_a?(Hash) && data["version"] == 2 && data["template_only"] == false
      raise ArgumentError, "Use a version 2 dataset with template_only: false"
    end

    @cases = data["cases"]
    unless @cases.is_a?(Array) && @cases.any? && @cases.all? { |entry| valid_case?(entry) }
      raise ArgumentError, "Each case needs a query, mode (keyword or vector), and expected IDs or library-relative paths"
    end
  end

  def call
    results = @cases.map { |entry| evaluate(entry) }
    {
      k: @limit,
      hit_rate: results.count { |result| result[:first_hit_rank] }.fdiv(results.size),
      mrr: results.sum { |result| result[:reciprocal_rank] }.fdiv(results.size),
      mean_recall_at_k: results.sum { |result| result[:recall_at_k] }.fdiv(results.size),
      cases: results
    }
  end

  private

  def valid_case?(entry)
    entry.is_a?(Hash) && entry["query"].is_a?(String) && !entry["query"].strip.empty? &&
      %w[keyword vector].include?(entry["mode"]) &&
      entry["expected"].is_a?(Array) && entry["expected"].any? &&
      entry["expected"].all? { |target| valid_target?(target) }
  end

  def valid_target?(target)
    return false unless target.is_a?(Hash) && target.size == 1
    return target["id"].is_a?(Integer) && target["id"].positive? if target.key?("id")

    path = target["path"]
    return false unless path.is_a?(String) && !path.match?(/[:\\\x00-\x1f]/)

    segments = path.split("/", -1)
    segments.size >= 2 && segments.none? { |segment| [ "", ".", ".." ].include?(segment) }
  end

  def evaluate(entry)
    query = entry.fetch("query")
    mode = entry.fetch("mode")
    expected = entry.fetch("expected").uniq
    records = if mode == "keyword"
      MemeSearchQuery.keyword(MemeSearchQuery.remove_stopwords(query), limit: @limit)
    else
      MemeSearchQuery.vector(query, limit: @limit)
    end
    ranking = records.map do |record|
      { "id" => record.id, "path" => File.join(record.image_path.name, record.name) }
    end
    expected_ranks = expected.filter_map do |target|
      key, value = target.first
      index = ranking.index { |result| result[key] == value }
      index + 1 if index
    end
    first_hit = expected_ranks.min

    {
      query: query,
      mode: mode,
      ranking: ranking,
      first_hit_rank: first_hit,
      reciprocal_rank: first_hit ? 1.0 / first_hit : 0.0,
      recall_at_k: expected_ranks.size.fdiv(expected.size)
    }
  end
end
