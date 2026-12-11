class CreateThecoreSettings < ActiveRecord::Migration[7.0]
  def change
    create_table :thecore_settings, if_not_exists: true do |t|
      t.boolean :enabled, default: true
      t.string :kind, null: false, default: 'string'
      t.string :ns, default: 'main'
      t.string :key, null: false
      t.text :raw
      t.string :label
      t.timestamps
    end

    add_index :thecore_settings, :key, if_not_exists: true
    add_index :thecore_settings, [:ns, :key], unique: true, if_not_exists: true
  end
end
