class ScopeTagsAndBulkOperationsToLibraryUsers < ActiveRecord::Migration[8.0]
  def up
    add_reference :tag_names, :library_user, foreign_key: true
    add_reference :image_description_bulk_operations, :library_user, foreign_key: true

    # Tag names are unique per owner. Single-user installs keep library_user_id NULL.
    remove_index :tag_names, :name
    add_index :tag_names, "COALESCE(library_user_id, 0), name", unique: true, name: "index_tag_names_on_owner_and_name"

    return unless select_value("SELECT 1 FROM library_users LIMIT 1")

    # Existing multi-user installs: global tags belong to the bootstrap admin...
    execute <<~SQL
      UPDATE tag_names SET library_user_id = (SELECT id FROM library_users ORDER BY id LIMIT 1)
      WHERE library_user_id IS NULL
    SQL

    # ...and every other owner gets a private copy of each tag used on their memes.
    execute <<~SQL
      INSERT INTO tag_names (name, color, library_user_id, created_at, updated_at)
      SELECT DISTINCT tag.name, tag.color, path.library_user_id, NOW(), NOW()
      FROM image_tags it
      JOIN tag_names tag ON tag.id = it.tag_name_id
      JOIN image_cores core ON core.id = it.image_core_id
      JOIN image_paths path ON path.id = core.image_path_id
      WHERE path.library_user_id IS NOT NULL AND path.library_user_id <> tag.library_user_id
      ON CONFLICT DO NOTHING
    SQL
    execute <<~SQL
      UPDATE image_tags it SET tag_name_id = own_tag.id
      FROM tag_names tag, image_cores core, image_paths path, tag_names own_tag
      WHERE tag.id = it.tag_name_id AND core.id = it.image_core_id AND path.id = core.image_path_id
        AND path.library_user_id IS NOT NULL AND path.library_user_id <> tag.library_user_id
        AND own_tag.library_user_id = path.library_user_id AND own_tag.name = tag.name
    SQL
  end

  def down
    # Fails if two owners use the same tag name; merge or rename those tags first.
    remove_index :tag_names, name: "index_tag_names_on_owner_and_name"
    add_index :tag_names, :name, unique: true
    remove_reference :image_description_bulk_operations, :library_user, foreign_key: true
    remove_reference :tag_names, :library_user, foreign_key: true
  end
end
