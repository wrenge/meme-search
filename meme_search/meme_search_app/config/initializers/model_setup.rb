require "informers"

loaded_model_name = loaded_dimensions = nil
$embedding_model = $embedding_dimensions = nil
Rails.application.config.to_prepare do
  configuration = SearchRanking::Configuration.current
  embedding_model_name = configuration.embedding_model

  if embedding_model_name != loaded_model_name
    baked_model_name = ENV.fetch("BAKED_EMBEDDING_MODEL", SearchRanking::Configuration::DEFAULT_EMBEDDING_MODEL)

    # Keep the baked model separate from models downloaded to the mounted volume.
    Informers.cache_dir = embedding_model_name == baked_model_name ? "/rails/models-default/informers" : "/rails/models/informers"
    model = Informers.pipeline("embedding", embedding_model_name) if embedding_model_name
    loaded_dimensions = model&.call("test")&.length
    $embedding_model = model
    loaded_model_name = embedding_model_name
  end

  expected_dimensions = configuration.local_dimensions
  if expected_dimensions && loaded_dimensions != expected_dimensions
    raise ArgumentError, "#{embedding_model_name} produces #{loaded_dimensions} dimensions, configured for #{expected_dimensions}"
  end

  snippet_vector = configuration.snippet_vector
  $embedding_dimensions = snippet_vector && loaded_dimensions
  if snippet_vector
    SearchRanking::SnippetIndex.prepare!(dimensions: loaded_dimensions, vector_name: snippet_vector.name)
  end
end
