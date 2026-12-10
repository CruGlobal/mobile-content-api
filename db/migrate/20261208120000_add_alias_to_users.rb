# frozen_string_literal: true

# The name a protected user is shown under in the admin dashboard. Kept apart
# from first_name, last_name and name because every login overwrites those with
# the person's real details from the identity provider.
class AddAliasToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :uses_alias, :boolean, default: false, null: false
    add_column :users, :alias_first_name, :string
    add_column :users, :alias_last_name, :string
  end
end
