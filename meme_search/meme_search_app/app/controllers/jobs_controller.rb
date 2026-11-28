# Background work of the viewer's library: description generation and search vectors.
class JobsController < ApplicationController
  before_action :require_upload_access

  def index
    memes = owned_memes
    @descriptions = {
      missing: memes.where(status: [ :not_started, :done ]).where("description IS NULL OR description = ?", "").count,
      in_queue: memes.where(status: :in_queue).count,
      processing: memes.where(status: :processing).count,
      failed: memes.where(status: :failed).count
    }
    @operations = owned_bulk_operations.active.order(created_at: :desc).map { |operation| [ operation, operation.status_snapshot ] }
    @current_operation = owned_bulk_operations.current

    @vectors = ImageVectors.new
    @vectors_missing = @vectors.missing(memes).count
    # The Solid Queue tables are shared by all users, so only admins see the queue length.
    @vector_jobs_waiting = waiting_jobs(RefreshImageVectorsJob, IndexSearchRankingJob) if admin_allowed?
  end

  # "Missing" for vectors: queue every meme that lacks a vector it could have.
  def missing_vectors
    ids = ImageVectors.new.missing(owned_memes).pluck(:id)
    ActiveJob.perform_all_later(ids.map { |id| RefreshImageVectorsJob.new(id) })
    redirect_to jobs_path, notice: "Queued #{helpers.pluralize(ids.size, "meme")} for search vectors.", status: :see_other
  end

  private

  def waiting_jobs(*job_classes)
    return unless defined?(SolidQueue::Job) && SolidQueue::Job.table_exists?

    SolidQueue::Job.where(class_name: job_classes.map(&:name), finished_at: nil).count
  end
end
