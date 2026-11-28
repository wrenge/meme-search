require "test_helper"

# Meme page toolbar and arrows, selection bulk actions, and the jobs page (single-user mode).
class MemeViewerAndSelectionTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "meme page has icon toolbar, download link and previous/next arrows in index order" do
    one, two, three = image_cores(:one), image_cores(:two), image_cores(:three)
    one.update_columns(updated_at: 3.days.ago)
    two.update_columns(updated_at: 2.days.ago)
    three.update_columns(updated_at: 1.day.ago)

    get image_core_path(two)

    assert_response :success
    assert_select "#back_to_memes[href=?][aria-label=?]", root_path, "Back to memes"
    assert_select "#download_meme[download=?]", two.name
    assert_select "#edit_meme[href=?]", edit_image_core_path(two)
    assert_select "form button#delete_meme"
    assert_select "#meme_more_menu form[action=?]", generate_description_image_core_path(two)
    assert_select "#previous_meme[href=?]", image_core_path(three)
    assert_select "#next_meme[href=?]", image_core_path(one)
    assert_select "[data-controller~='meme-nav'][data-meme-nav-next-value=?]", image_core_path(one)
  end

  test "index offers selection with bulk actions" do
    get root_path

    assert_select "#selection_bar.hidden"
    assert_select "#selection_bar form[action=?]", bulk_destroy_image_cores_path
    assert_select "#selection_bar form[action=?]", bulk_generate_descriptions_image_cores_path
    assert_select "[data-selection-target='item'][data-meme-id='#{image_cores(:one).id}'] button[data-action='selection#toggle']"
  end

  test "bulk delete removes the selected memes" do
    one, two = image_cores(:one), image_cores(:two)
    stub_request(:delete, /remove_job/).to_return(status: 200, body: "ok")

    assert_difference "ImageCore.count", -2 do
      post bulk_destroy_image_cores_path, params: { image_core_ids: [ one.id, two.id ] }
    end
    assert_redirected_to root_path
    assert_equal "Deleted 2 memes.", flash[:notice]
  end

  test "refreshing vectors queues forced jobs for one or many memes" do
    one, two = image_cores(:one), image_cores(:two)

    assert_enqueued_with(job: RefreshImageVectorsJob, args: [ one.id, true ]) do
      post refresh_vectors_image_core_path(one)
    end
    assert_enqueued_jobs 2, only: RefreshImageVectorsJob do
      post bulk_refresh_vectors_image_cores_path, params: { image_core_ids: "#{one.id},#{two.id}" }
    end
  end

  test "jobs page shows description counts and queues missing vectors" do
    get jobs_path

    assert_response :success
    assert_select "#description_jobs #descriptions_missing"
    assert_select "#vector_jobs"
    assert_select "#settings_tabs a#settings_jobs_tab[href=?]", jobs_path
    assert_select "nav a#settings[href=?]", settings_tag_names_path

    expected = ImageVectors.new.missing(ImageCore.all).count
    assert_enqueued_jobs expected, only: RefreshImageVectorsJob do
      post missing_vectors_jobs_path
    end
    assert_redirected_to jobs_path
  end
end
