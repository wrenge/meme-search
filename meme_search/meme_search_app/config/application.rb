require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module MemeSearch
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    if defined?(Dotenv)
      root = "./"
      dotenv_path = File.join(root, ".env")
      Dotenv.load(dotenv_path) if File.exist?(dotenv_path)
    end

    config.active_job.queue_adapter = :solid_queue
    if ENV["MEME_SEARCH_MULTI_USER"] == "true"
      if Rails.env.production? && ENV["SECRET_KEY_BASE"].to_s.bytesize < 64
        raise "Set a strong, persistent SECRET_KEY_BASE for multi-user mode."
      end
      config.public_file_server.enabled = false
      require_relative "../lib/static_ui_files"
      config.middleware.use StaticUiFiles, File.expand_path("../public", __dir__)
      config.session_store :cookie_store, key: "_meme_search_library", secure: Rails.env.production?, same_site: :lax
    end
  end
end
