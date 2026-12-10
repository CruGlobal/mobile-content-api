# frozen_string_literal: true

require "rails_helper"

describe "Alias users", type: :request do
  let(:admin) { FactoryBot.create(:user, admin: true) }
  let!(:alias_user) do
    FactoryBot.create(:user, :alias, first_name: "Bruce", last_name: "Wayne",
      name: "Bruce Wayne", email: "bruce@gotham.org", sso_guid: "bruce-guid")
  end

  let(:real_identity) do
    {
      "given-name" => "Bruce", "family-name" => "Wayne", "name" => "Bruce Wayne",
      "email" => "bruce@gotham.org", "sso-guid" => "bruce-guid"
    }
  end
  let(:hidden_identity) { real_identity.transform_values { nil } }
  let(:alias_identity) do
    {"uses-alias" => true, "alias-given-name" => "Alex", "alias-family-name" => "Rivers"}
  end

  def headers_for(user)
    {
      "Accept" => "application/vnd.api+json",
      "Content-Type" => "application/vnd.api+json",
      "Authorization" => AuthToken.encode({user_id: user.id})
    }
  end

  def json = JSON.parse(response.body)

  def expect_no_real_identity
    real_identity.each_value { |value| expect(response.body).not_to include(value) }
  end

  it "shows an admin only the alias in the listing" do
    get "/users", headers: headers_for(admin)

    row = json["data"].find { |user| user["id"] == alias_user.id.to_s }
    expect(row["attributes"]).to include(alias_identity.merge(hidden_identity))
    expect_no_real_identity
  end

  it "shows an admin only the alias on a single user" do
    get "/users/#{alias_user.id}", headers: headers_for(admin)

    expect(json["data"]["attributes"]).to include(alias_identity.merge(hidden_identity))
    expect_no_real_identity
  end

  it "does not give up the identity to a request for specific fields" do
    get "/users/#{alias_user.id}", params: {fields: {user: "email,name,sso-guid"}}, headers: headers_for(admin)

    expect(response).to have_http_status(:ok)
    expect_no_real_identity
  end

  it "shows an admin only the alias after an update" do
    patch "/users/#{alias_user.id}",
      params: {data: {type: "user", attributes: {admin: true}}}.to_json, headers: headers_for(admin)

    expect(response).to have_http_status(:ok)
    expect(json["data"]["attributes"]).to include(alias_identity.merge(hidden_identity))
    expect_no_real_identity
  end

  it "shows the user their own full profile" do
    ["me", alias_user.id].each do |id|
      get "/users/#{id}", headers: headers_for(alias_user)

      expect(json["data"]["attributes"]).to include(alias_identity.merge(real_identity))
    end
  end

  it "shows the user their own full profile when they redeem an invite" do
    invite = FactoryBot.create(:user_invite, :alias, email: alias_user.email)

    post "/users/me/accept-invite",
      params: {data: {attributes: {token: invite.token}}}.to_json, headers: headers_for(alias_user)

    expect(json["data"]["attributes"]).to include(alias_identity.merge(real_identity))
  end

  it "leaves everyone else's details visible to an admin" do
    user = FactoryBot.create(:user, email: "clark@dailyplanet.com")

    get "/users/#{user.id}", headers: headers_for(admin)

    expect(json["data"]["attributes"]).to include(
      "email" => "clark@dailyplanet.com", "given-name" => "Wonder", "sso-guid" => user.sso_guid,
      "uses-alias" => false, "alias-given-name" => nil, "alias-family-name" => nil
    )
  end
end
