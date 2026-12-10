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

ActiveRecord::Schema[8.1].define(version: 2026_12_08_120100) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_stat_statements"
  enable_extension "uuid-ossp"

  create_table "access_codes", id: :serial, force: :cascade do |t|
    t.string "code", null: false
    t.datetime "expiration", precision: nil, default: "2016-01-01 01:00:00", null: false
    t.index ["code"], name: "index_access_codes_on_code", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", precision: nil, null: false
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.integer "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "attachments", id: :serial, force: :cascade do |t|
    t.string "file_file_name"
    t.string "file_content_type"
    t.string "file_file_size"
    t.string "file_updated_at"
    t.integer "resource_id"
    t.boolean "is_zipped", default: false, null: false
    t.string "sha256"
    t.string "filename"
    t.index ["resource_id"], name: "index_attachments_on_resource_id"
  end

  create_table "attributes", id: :serial, force: :cascade do |t|
    t.string "key", null: false
    t.string "value", null: false
    t.boolean "is_translatable", default: false
    t.integer "resource_id", null: false
    t.index ["key", "resource_id"], name: "index_attributes_on_key_and_resource_id", unique: true
    t.index ["resource_id"], name: "index_attributes_on_resource_id"
  end

  create_table "auth_tokens", id: :serial, force: :cascade do |t|
    t.string "token", null: false
    t.integer "access_code_id", null: false
    t.datetime "expiration", precision: nil, default: "2016-01-01 01:00:00", null: false
    t.index ["access_code_id"], name: "index_auth_tokens_on_access_code_id"
    t.index ["token"], name: "index_auth_tokens_on_token", unique: true
  end

  create_table "custom_manifests", id: :serial, force: :cascade do |t|
    t.string "structure", null: false
    t.integer "resource_id", null: false
    t.integer "language_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["language_id"], name: "index_custom_manifests_on_language_id"
    t.index ["resource_id", "language_id"], name: "index_custom_manifests_on_resource_id_and_language_id", unique: true
    t.index ["resource_id"], name: "index_custom_manifests_on_resource_id"
  end

  create_table "custom_pages", id: :serial, force: :cascade do |t|
    t.string "structure", null: false
    t.integer "page_id", null: false
    t.integer "language_id", null: false
    t.index ["language_id"], name: "index_custom_pages_on_language_id"
    t.index ["page_id", "language_id"], name: "index_custom_pages_on_page_id_and_language_id", unique: true
    t.index ["page_id"], name: "index_custom_pages_on_page_id"
  end

  create_table "custom_tips", force: :cascade do |t|
    t.string "structure", null: false
    t.integer "tip_id", null: false
    t.integer "language_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["language_id"], name: "index_custom_tips_on_language_id"
    t.index ["tip_id", "language_id"], name: "index_custom_tips_on_tip_id_and_language_id", unique: true
    t.index ["tip_id"], name: "index_custom_tips_on_tip_id"
  end

  create_table "deletion_requests", force: :cascade do |t|
    t.string "provider"
    t.string "uid"
    t.string "pid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pid"], name: "index_deletion_requests_on_pid"
  end

  create_table "destinations", id: :serial, force: :cascade do |t|
    t.string "url", null: false
    t.string "route_id"
    t.string "access_key_id"
    t.string "access_key_secret"
    t.string "service_type", null: false
    t.string "service_name"
  end

  create_table "favorite_tools", force: :cascade do |t|
    t.integer "tool_id"
    t.integer "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "follow_ups", id: :serial, force: :cascade do |t|
    t.string "email", null: false
    t.string "name"
    t.integer "language_id", null: false
    t.integer "destination_id", null: false
    t.index ["destination_id"], name: "index_follow_ups_on_destination_id"
    t.index ["language_id"], name: "index_follow_ups_on_language_id"
  end

  create_table "global_activity_analytics", id: :integer, default: 1, force: :cascade do |t|
    t.integer "users", default: 0, null: false
    t.integer "countries", default: 0, null: false
    t.integer "launches", default: 0, null: false
    t.integer "gospel_presentations", default: 0, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["id"], name: "index_global_activity_analytics_on_id", unique: true
  end

  create_table "language_attributes", force: :cascade do |t|
    t.integer "language_id", null: false
    t.integer "resource_id", null: false
    t.string "key", null: false
    t.string "value", null: false
    t.boolean "is_translatable", default: false
    t.index ["key", "resource_id", "language_id"], name: "index_language_attributes_unique", unique: true
    t.index ["resource_id"], name: "index_language_attributes_on_resource_id"
  end

  create_table "languages", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.string "direction", default: "ltr"
    t.boolean "force_language_name", default: false
    t.string "crowdin_code"
    t.index ["code"], name: "index_languages_on_code", unique: true
  end

  create_table "pages", id: :serial, force: :cascade do |t|
    t.string "filename", null: false
    t.string "structure", null: false
    t.integer "resource_id", null: false
    t.integer "position", null: false
    t.index ["position", "resource_id"], name: "index_pages_on_position_and_resource_id", unique: true
    t.index ["resource_id"], name: "index_pages_on_resource_id"
  end

  create_table "resource_default_orders", force: :cascade do |t|
    t.integer "position"
    t.integer "resource_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "language_id"
    t.index ["language_id"], name: "index_resource_default_orders_on_language_id"
    t.index ["resource_id", "language_id"], name: "index_resource_default_orders_on_resource_id_and_language_id", unique: true
    t.index ["resource_id"], name: "index_resource_default_orders_on_resource_id"
  end

  create_table "resource_score_permissions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "country", null: false
    t.integer "language_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["language_id"], name: "index_resource_score_permissions_on_language_id"
    t.index ["user_id", "country", "language_id"], name: "index_resource_score_permissions_on_user_country_language", unique: true, where: "(language_id IS NOT NULL)"
    t.index ["user_id", "country"], name: "index_resource_score_permissions_on_user_country_wildcard", unique: true, where: "(language_id IS NULL)"
    t.index ["user_id"], name: "index_resource_score_permissions_on_user_id"
  end

  create_table "resource_scores", force: :cascade do |t|
    t.integer "resource_id"
    t.boolean "featured"
    t.string "country"
    t.integer "score"
    t.float "user_score_average"
    t.integer "user_score_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "featured_order"
    t.integer "language_id"
    t.index ["language_id", "country"], name: "index_resource_scores_on_language_id_and_country"
    t.index ["resource_id", "language_id", "country"], name: "idx_on_resource_id_language_id_country_2842b155a9", unique: true
    t.index ["resource_id"], name: "index_resource_scores_on_resource_id"
  end

  create_table "resource_tool_groups", force: :cascade do |t|
    t.integer "resource_id", null: false
    t.bigint "tool_group_id", null: false
    t.float "suggestions_weight"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["resource_id"], name: "index_resource_tool_groups_on_resource_id"
    t.index ["tool_group_id"], name: "index_resource_tool_groups_on_tool_group_id"
  end

  create_table "resource_types", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.string "dtd_file", null: false
    t.index ["name"], name: "index_resource_types_on_name", unique: true
  end

  create_table "resources", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.string "abbreviation", null: false
    t.integer "crowdin_project_id"
    t.integer "system_id", null: false
    t.string "description"
    t.integer "resource_type_id", null: false
    t.string "manifest"
    t.integer "total_views", default: 0, null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.bigint "metatool_id"
    t.bigint "default_variant_id"
    t.index ["abbreviation"], name: "index_resources_on_abbreviation", unique: true
    t.index ["default_variant_id"], name: "index_resources_on_default_variant_id"
    t.index ["metatool_id"], name: "index_resources_on_metatool_id"
    t.index ["resource_type_id"], name: "index_resources_on_resource_type_id"
    t.index ["system_id"], name: "index_resources_on_system_id"
  end

  create_table "rule_countries", force: :cascade do |t|
    t.bigint "tool_group_id", null: false
    t.string "countries", default: [], array: true
    t.boolean "negative_rule", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tool_group_id"], name: "index_rule_countries_on_tool_group_id"
  end

  create_table "rule_languages", force: :cascade do |t|
    t.bigint "tool_group_id", null: false
    t.string "languages", default: [], array: true
    t.boolean "negative_rule", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tool_group_id"], name: "index_rule_languages_on_tool_group_id"
  end

  create_table "rule_praxes", force: :cascade do |t|
    t.bigint "tool_group_id", null: false
    t.integer "openness", default: [], array: true
    t.integer "confidence", default: [], array: true
    t.boolean "negative_rule", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tool_group_id"], name: "index_rule_praxes_on_tool_group_id"
  end

  create_table "systems", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_systems_on_name", unique: true
  end

  create_table "tips", force: :cascade do |t|
    t.integer "resource_id"
    t.string "name"
    t.string "structure"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["resource_id", "name"], name: "index_tips_on_resource_id_and_name", unique: true
  end

  create_table "tool_groups", force: :cascade do |t|
    t.string "name"
    t.float "suggestions_weight"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "translated_attributes", force: :cascade do |t|
    t.integer "resource_id"
    t.string "key"
    t.string "crowdin_phrase_id"
    t.boolean "required", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "translated_pages", id: :serial, force: :cascade do |t|
    t.string "value", null: false
    t.integer "language_id", null: false
    t.integer "resource_id", null: false
    t.index ["language_id"], name: "index_translated_pages_on_language_id"
    t.index ["resource_id"], name: "index_translated_pages_on_resource_id"
  end

  create_table "translation_attributes", id: :serial, force: :cascade do |t|
    t.string "value", null: false
    t.integer "translation_id", null: false
    t.string "key"
    t.index ["translation_id"], name: "index_translation_attributes_on_translation_id"
  end

  create_table "translations", id: :serial, force: :cascade do |t|
    t.boolean "is_published", default: false
    t.integer "version", default: 1, null: false
    t.integer "resource_id", null: false
    t.integer "language_id", null: false
    t.string "translated_name"
    t.string "translated_description"
    t.string "manifest_name"
    t.string "translated_tagline"
    t.text "publishing_errors"
    t.index ["language_id"], name: "index_translations_on_language_id"
    t.index ["resource_id", "language_id", "version"], name: "index_translations_on_resource_id_and_language_id_and_version", unique: true
    t.index ["resource_id"], name: "index_translations_on_resource_id"
  end

  create_table "user_attributes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "key"
    t.string "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_user_attributes_on_user_id"
  end

  create_table "user_counters", force: :cascade do |t|
    t.integer "user_id"
    t.string "counter_name"
    t.integer "count", default: 0
    t.float "decayed_count", default: 0.0
    t.date "last_decay", default: -> { "now()" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "counter_name"], name: "index_user_counters_on_user_id_and_counter_name", unique: true
  end

  create_table "user_invites", force: :cascade do |t|
    t.citext "email", null: false
    t.string "first_name"
    t.string "last_name"
    t.boolean "uses_alias", default: false, null: false
    t.boolean "admin", default: false, null: false
    t.jsonb "grants", default: {}, null: false
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.bigint "invited_by_id"
    t.bigint "accepted_by_id"
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_user_invites_on_accepted_by_id"
    t.index ["email"], name: "index_user_invites_on_email"
    t.index ["expires_at"], name: "index_user_invites_on_expires_at"
    t.index ["invited_by_id"], name: "index_user_invites_on_invited_by_id"
    t.index ["token"], name: "index_user_invites_on_token", unique: true
  end

  create_table "user_training_tips", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "tool_id", null: false
    t.bigint "language_id", null: false
    t.string "tip_id"
    t.boolean "is_completed"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["language_id"], name: "index_user_training_tips_on_language_id"
    t.index ["tool_id"], name: "index_user_training_tips_on_tool_id"
    t.index ["user_id", "tool_id", "language_id", "tip_id"], name: "training-tips-unique-index", unique: true
    t.index ["user_id"], name: "index_user_training_tips_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "first_name"
    t.string "last_name"
    t.citext "email", null: false
    t.string "sso_guid"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "admin", default: false, null: false
    t.string "short_name"
    t.string "facebook_user_id"
    t.string "gr_master_person_id"
    t.string "google_user_id"
    t.string "apple_user_id"
    t.string "name"
    t.boolean "uses_alias", default: false, null: false
    t.string "alias_first_name"
    t.string "alias_last_name"
    t.index ["email"], name: "index_users_on_email"
    t.index ["sso_guid"], name: "index_users_on_sso_guid", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "attachments", "resources"
  add_foreign_key "attributes", "resources"
  add_foreign_key "auth_tokens", "access_codes"
  add_foreign_key "custom_manifests", "languages"
  add_foreign_key "custom_manifests", "resources"
  add_foreign_key "custom_pages", "languages"
  add_foreign_key "custom_pages", "pages"
  add_foreign_key "follow_ups", "destinations"
  add_foreign_key "follow_ups", "languages"
  add_foreign_key "pages", "resources"
  add_foreign_key "resource_score_permissions", "languages", on_delete: :cascade
  add_foreign_key "resource_score_permissions", "users"
  add_foreign_key "resource_tool_groups", "resources"
  add_foreign_key "resource_tool_groups", "tool_groups"
  add_foreign_key "resources", "resource_types"
  add_foreign_key "resources", "resources", column: "default_variant_id"
  add_foreign_key "resources", "resources", column: "metatool_id"
  add_foreign_key "resources", "systems"
  add_foreign_key "rule_countries", "tool_groups"
  add_foreign_key "rule_languages", "tool_groups"
  add_foreign_key "rule_praxes", "tool_groups"
  add_foreign_key "translated_pages", "languages"
  add_foreign_key "translated_pages", "resources"
  add_foreign_key "translation_attributes", "translations"
  add_foreign_key "translations", "languages"
  add_foreign_key "translations", "resources"
  add_foreign_key "user_attributes", "users"
  add_foreign_key "user_invites", "users", column: "accepted_by_id", on_delete: :nullify
  add_foreign_key "user_invites", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "user_training_tips", "languages"
  add_foreign_key "user_training_tips", "resources", column: "tool_id"
  add_foreign_key "user_training_tips", "users"
end
