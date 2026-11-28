# frozen_string_literal: true

namespace :search_ranking do
  desc "Backfill enabled search channels for the existing corpus. Set FORCE=1 to refresh existing entries."
  task backfill: :environment do
    configuration = SearchRanking::Configuration.current
    if configuration.indexed_channels.empty?
      puts "No configured channels require indexing"
      next
    end

    indexer = SearchRanking::Indexer.new(configuration)
    failures = 0
    ImageCore.includes(:image_path).find_each do |image|
      indexer.call(image, force: ENV["FORCE"] == "1")
    rescue SearchRanking::Inference::Error => e
      failures += 1
      warn "Image #{image.id}: #{e.message}"
    end
    abort "Indexing failed for #{failures} images. Rerun to retry them." if failures.positive?
    puts "Search ranking backfill complete"
  end
end
