# frozen_string_literal: true

class UserSerializer < ActiveModel::Serializer
  type "user"
  attributes :sso_guid, :created_at, :name, :email, :admin
  attribute :first_name, key: "given-name"
  attribute :last_name, key: "family-name"
  attribute :uses_alias, key: "uses-alias"
  attribute :alias_first_name, key: "alias-given-name"
  attribute :alias_last_name, key: "alias-family-name"

  # Lets a client learn its own access from the profile request it already makes.
  attribute :resource_score_grants, key: "resource-score-grants"

  has_many :tools, key: "favorite-tools"
  has_many :user_training_tips, key: "training-tips"

  # Who the person really is. An alias exists to keep this from everyone else,
  # superadmins included, so only the user themselves gets it back.
  %i[sso_guid name email first_name last_name].each do |field|
    define_method(field) { object.public_send(field) unless identity_hidden? }
  end

  def created_at
    object.created_at.iso8601 # without this, the default serializer datetime will add 3 ms digits which we prefer not to have
  end

  def attributes(*args)
    hash = super
    object.user_attributes.each { |attribute| hash["attr_#{attribute.key}"] = attribute.value }
    hash
  end

  private

  # scope is the controller's current_user. Without one, the identity stays hidden.
  def identity_hidden?
    object.uses_alias? && object != scope
  end
end
