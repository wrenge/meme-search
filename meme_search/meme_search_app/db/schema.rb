# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_11_28_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "vector"

  create_table "description_provider_settings", force: :cascade do |t|
    t.integer "singleton_key", default: 0, null: false
    t.string "provider", default: "local", null: false
    t.string "openai_base_url", default: "https://api.openai.com/v1", null: false
    t.string "openai_model", default: "gpt-4o-mini", null: false
    t.text "openai_api_key_ciphertext"
    t.string "openai_key_last_four"
    t.string "openai_last_test_status", default: "not_tested", null: false
    t.datetime "openai_last_tested_at"
    t.text "openai_last_test_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["singleton_key"], name: "index_description_provider_settings_on_singleton_key", unique: true
    t.check_constraint "singleton_key = 0", name: "description_provider_settings_singleton_key_check"
  end

  create_table "image_cores", force: :cascade do |t|
    t.bigint "image_path_id", null: false
    t.string "name", limit: 100
    t.string "description", limit: 500
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["image_path_id"], name: "index_image_cores_on_image_path_id"
  end

  create_table "image_description_bulk_operations", force: :cascade do |t|
    t.string "provider", null: false
    t.boolean "provider_queued", default: true, null: false
    t.integer "status", default: 0, null: false
    t.integer "total_count", default: 0, null: false
    t.jsonb "filter_params", default: {}, null: false
    t.datetime "started_at", null: false
    t.datetime "completed_at"
    t.datetime "canceled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "library_user_id"
    t.index ["library_user_id"], name: "index_image_description_bulk_operations_on_library_user_id"
  end

  create_table "image_description_generation_attempts", force: :cascade do |t|
    t.bigint "image_core_id", null: false
    t.string "provider", null: false
    t.integer "status", default: 0, null: false
    t.jsonb "provider_settings", default: {}, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "canceled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "image_description_bulk_operation_id"
    t.index ["image_core_id"], name: "index_generation_attempts_one_active_per_image", unique: true, where: "(status = ANY (ARRAY[0, 1]))"
    t.index ["image_core_id"], name: "index_image_description_generation_attempts_on_image_core_id"
    t.index ["image_description_bulk_operation_id"], name: "index_generation_attempts_on_bulk_operation_id"
  end

  create_table "image_embeddings", force: :cascade do |t|
    t.bigint "image_core_id", null: false
    t.string "snippet"
    t.vector "embedding", limit: 384
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["image_core_id"], name: "index_image_embeddings_on_image_core_id"
  end

  create_table "image_paths", force: :cascade do |t|
    t.string "name", limit: 300
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "scan_frequency_minutes"
    t.datetime "last_scanned_at"
    t.integer "scan_status", default: 0, null: false
    t.text "last_scan_error"
    t.boolean "currently_scanning", default: false, null: false
    t.integer "last_scan_duration_ms"
    t.bigint "library_user_id"
    t.index ["last_scanned_at"], name: "index_image_paths_on_last_scanned_at"
    t.index ["library_user_id"], name: "index_image_paths_on_library_user_id"
    t.index ["name"], name: "index_image_paths_on_name", unique: true
    t.index ["scan_frequency_minutes"], name: "index_image_paths_on_scan_frequency_minutes"
  end

  create_table "image_tags", force: :cascade do |t|
    t.bigint "image_core_id", null: false
    t.bigint "tag_name_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["image_core_id"], name: "index_image_tags_on_image_core_id"
    t.index ["tag_name_id"], name: "index_image_tags_on_tag_name_id"
  end

  create_table "image_to_texts", force: :cascade do |t|
    t.string "name"
    t.string "resource"
    t.string "description"
    t.boolean "current", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "library_users", force: :cascade do |t|
    t.string "email", null: false
    t.string "role", null: false
    t.boolean "enabled", default: true, null: false
    t.integer "session_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_library_users_on_email", unique: true
    t.check_constraint "email::text = lower(btrim(email::text))", name: "library_users_normalized_email"
    t.check_constraint "role::text = ANY (ARRAY['readonly'::character varying::text, 'upload'::character varying::text, 'admin'::character varying::text])", name: "library_users_valid_role"
  end

  create_table "meme_album_items", force: :cascade do |t|
    t.bigint "meme_album_id", null: false
    t.bigint "image_core_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["image_core_id"], name: "index_meme_album_items_on_image_core_id"
    t.index ["meme_album_id", "image_core_id"], name: "index_meme_album_items_on_meme_album_id_and_image_core_id", unique: true
    t.index ["meme_album_id"], name: "index_meme_album_items_on_meme_album_id"
  end

  create_table "meme_album_shares", force: :cascade do |t|
    t.bigint "meme_album_id", null: false
    t.bigint "library_user_id", null: false
    t.string "permission", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["library_user_id"], name: "index_meme_album_shares_on_library_user_id"
    t.index ["meme_album_id", "library_user_id"], name: "index_meme_album_shares_on_meme_album_id_and_library_user_id", unique: true
    t.index ["meme_album_id"], name: "index_meme_album_shares_on_meme_album_id"
    t.check_constraint "permission::text = ANY (ARRAY['ro'::character varying::text, 'rw'::character varying::text])", name: "meme_album_shares_valid_permission"
  end

  create_table "meme_albums", force: :cascade do |t|
    t.bigint "library_user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["library_user_id"], name: "index_meme_albums_on_library_user_id"
  end

  create_table "search_ranking_documents", force: :cascade do |t|
    t.bigint "image_core_id", null: false
    t.string "channel_key", null: false
    t.string "input", null: false
    t.string "fingerprint", null: false
    t.text "source_description"
    t.vector "embedding"
    t.binary "token_vectors"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["channel_key", "image_core_id"], name: "idx_on_channel_key_image_core_id_19d54be891"
    t.index ["image_core_id"], name: "index_search_ranking_documents_on_image_core_id"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "tag_names", force: :cascade do |t|
    t.string "name", limit: 20
    t.string "color", limit: 20, default: "red"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "library_user_id"
    t.index "COALESCE(library_user_id, (0)::bigint), name", name: "index_tag_names_on_owner_and_name", unique: true
    t.index ["library_user_id"], name: "index_tag_names_on_library_user_id"
  end

  add_foreign_key "image_cores", "image_paths"
  add_foreign_key "image_description_bulk_operations", "library_users"
  add_foreign_key "image_description_generation_attempts", "image_cores"
  add_foreign_key "image_description_generation_attempts", "image_description_bulk_operations", on_delete: :nullify
  add_foreign_key "image_embeddings", "image_cores"
  add_foreign_key "image_paths", "library_users"
  add_foreign_key "image_tags", "image_cores"
  add_foreign_key "image_tags", "tag_names"
  add_foreign_key "meme_album_items", "image_cores", on_delete: :cascade
  add_foreign_key "meme_album_items", "meme_albums", on_delete: :cascade
  add_foreign_key "meme_album_shares", "library_users"
  add_foreign_key "meme_album_shares", "meme_albums", on_delete: :cascade
  add_foreign_key "meme_albums", "library_users"
  add_foreign_key "search_ranking_documents", "image_cores", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "tag_names", "library_users"
end
