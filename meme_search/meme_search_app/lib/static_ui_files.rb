require "rack/cascade"
require "rack/files"
require "rack/urlmap"

class StaticUiFiles
  ROOT_FILES = %w[/icon.png /icon.svg /manifest.json].freeze

  def initialize(app, public_root)
    compiled_assets = Rack::URLMap.new("/assets" => Rack::Files.new(File.join(public_root, "assets")))
    @assets = Rack::Cascade.new([compiled_assets, app], [404])
    @root_files = Rack::Files.new(public_root)
  end

  def call(env)
    return @root_files.call(env) if ROOT_FILES.include?(env["PATH_INFO"])

    @assets.call(env)
  end
end
