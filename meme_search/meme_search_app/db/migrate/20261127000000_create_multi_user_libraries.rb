class CreateMultiUserLibraries < ActiveRecord::Migration[8.0]
  def change
    create_table :library_users do |t|
      t.string :email, null: false
      t.string :role, null: false
      t.boolean :enabled, null: false, default: true
      t.integer :session_version, null: false, default: 0
      t.timestamps
    end
    add_index :library_users, :email, unique: true
    add_check_constraint :library_users, "email = lower(btrim(email))", name: "library_users_normalized_email"
    add_check_constraint :library_users, "role IN ('readonly', 'upload', 'admin')", name: "library_users_valid_role"

    add_reference :image_paths, :library_user, foreign_key: true

    create_table :meme_albums do |t|
      t.references :library_user, null: false, foreign_key: true
      t.string :name, null: false
      t.timestamps
    end

    create_table :meme_album_items do |t|
      t.references :meme_album, null: false, foreign_key: { on_delete: :cascade }
      t.references :image_core, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :meme_album_items, [:meme_album_id, :image_core_id], unique: true

    create_table :meme_album_shares do |t|
      t.references :meme_album, null: false, foreign_key: { on_delete: :cascade }
      t.references :library_user, null: false, foreign_key: true
      t.string :permission, null: false
      t.timestamps
    end
    add_index :meme_album_shares, [:meme_album_id, :library_user_id], unique: true
    add_check_constraint :meme_album_shares, "permission IN ('ro', 'rw')", name: "meme_album_shares_valid_permission"
  end
end
