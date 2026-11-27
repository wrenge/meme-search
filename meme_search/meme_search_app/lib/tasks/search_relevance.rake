require "json"

namespace :search do
  desc "Evaluate ranked search results against a labeled YAML dataset"
  task relevance: :environment do
    dataset = ENV["DATASET"]
    abort "Usage: bin/rails search:relevance DATASET=/path/to/dataset.yml K=10" if dataset.blank?

    report = SearchRelevanceEvaluator.new(dataset: dataset, limit: ENV.fetch("K", "10")).call
    puts JSON.pretty_generate(report)
  rescue ArgumentError, Psych::Exception, SystemCallError => error
    abort "Search relevance evaluation failed: #{error.message}"
  end
end
