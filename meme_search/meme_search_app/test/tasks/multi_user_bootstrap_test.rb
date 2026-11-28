require "test_helper"
require "rake"

class MultiUserBootstrapTest < ActiveSupport::TestCase
  setup do
    unless Rake::Task.task_defined?("multi_user:bootstrap")
      Rake::Task.define_task(:environment) unless Rake::Task.task_defined?(:environment)
      load Rails.root.join("lib/tasks/multi_user.rake")
    end
    @bootstrap = Rake::Task["multi_user:bootstrap"]
    @email = ENV.delete("EMAIL")
    @bootstrap_email = ENV["MEME_SEARCH_BOOTSTRAP_EMAIL"]
    ENV["MEME_SEARCH_BOOTSTRAP_EMAIL"] = "owner@example.com"
  end

  teardown do
    ENV["EMAIL"] = @email
    ENV["MEME_SEARCH_BOOTSTRAP_EMAIL"] = @bootstrap_email
  end

  test "the first user inherits all existing memes and retries preserve their data and ownership" do
    original_memes = ImageCore.order(:id).pluck(:id, :description)
    original_vectors = ImageEmbedding.order(:id).pluck(:id, :embedding)
    Dir.mktmpdir do |root|
      ImagePath.find_each { |path| FileUtils.mkdir_p(File.join(root, path.name)) }
      with_private_media(root) do
        capture_io { @bootstrap.invoke }
        owner = LibraryUser.find_by!(email: "owner@example.com")
        assert owner.admin?
        assert_equal ImagePath.count, owner.image_paths.count
        assert_equal original_memes, owner.accessible_memes.order(:id).pluck(:id, :description)
        assert_equal original_vectors, ImageEmbedding.order(:id).pluck(:id, :embedding)

        guest = LibraryUser.create!(email: "guest@example.com", role: "upload")
        assert_empty guest.accessible_memes
        @bootstrap.reenable
        assert_no_difference "LibraryUser.count" do
          capture_io { @bootstrap.invoke }
        end

        ENV["MEME_SEARCH_BOOTSTRAP_EMAIL"] = guest.email
        @bootstrap.reenable
        capture_io { assert_raises(SystemExit) { @bootstrap.invoke } }
        assert_equal ImagePath.count, owner.image_paths.count
        assert_empty guest.accessible_memes
      end
    end
  end

  test "a missing private media directory leaves the legacy ownership untouched" do
    Dir.mktmpdir do |root|
      with_private_media(root) do
        assert_no_difference "LibraryUser.count" do
          capture_io { assert_raises(SystemExit) { @bootstrap.invoke } }
        end
        assert_equal ImagePath.count, ImagePath.where(library_user_id: nil).count
      end
    end
  end

  private

  def with_private_media(root, &block)
    @bootstrap.reenable
    MultiUserMode.stub(:enabled?, true) do
      MultiUserMode.stub(:media_root, Pathname.new(root), &block)
    end
  end
end
