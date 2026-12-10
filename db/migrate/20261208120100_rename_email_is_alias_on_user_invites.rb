# frozen_string_literal: true

# The invited email is always the person's real one now; the alias is the name.
class RenameEmailIsAliasOnUserInvites < ActiveRecord::Migration[8.1]
  def change
    rename_column :user_invites, :email_is_alias, :uses_alias
  end
end
