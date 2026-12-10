# frozen_string_literal: true

require "rails_helper"

describe "UserInvite acceptance", type: :request do
  let(:user) { FactoryBot.create(:user, admin: false) }
  let(:english) { Language.find_or_create_by!(code: "en") { |l| l.name = "English" } }
  let(:spanish) { Language.find_or_create_by!(code: "es") { |l| l.name = "Spanish" } }
  let(:path) { "/users/me/accept-invite" }

  def headers_for(user)
    {
      "Accept" => "application/vnd.api+json",
      "Content-Type" => "application/vnd.api+json",
      "Authorization" => AuthToken.encode({user_id: user.id})
    }
  end

  def accept(token, as: user)
    post path, params: {data: {attributes: {token: token}}}.to_json, headers: headers_for(as)
  end

  it "rejects an anonymous caller" do
    invite = FactoryBot.create(:user_invite)

    post path,
      params: {data: {attributes: {token: invite.token}}}.to_json,
      headers: {"Accept" => "application/vnd.api+json", "Content-Type" => "application/vnd.api+json"}

    expect(response).to have_http_status(:unauthorized)
    expect(invite.reload).to be_pending
  end

  it "requires a token" do
    accept("")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "answers 422 and leaves the invite pending when the user cannot be saved" do
    invite = FactoryBot.create(:user_invite, :superadmin, email: user.email)
    # Stubbed: a real user who passes the recipient check has no invalid field left.
    user.errors.add(:email, :blank)
    allow_any_instance_of(User).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(user))

    accept(invite.token)

    expect(response).to have_http_status(:unprocessable_content)
    expect(invite.reload).to be_pending
    expect(user.reload.admin).to be false
  end

  it "applies the grants and answers with the refreshed user" do
    spanish
    invite = FactoryBot.create(:user_invite, email: user.email, grants: {"mx" => ["es"]})

    accept(invite.token)

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json["data"]["type"]).to eq("user")
    expect(json["data"]["id"]).to eq(user.id.to_s)
    expect(json["data"]["attributes"]["resource-score-grants"]).to eq({"mx" => ["es"]})
    expect(json["meta"]).to eq({"accepted-invite-id" => invite.id.to_s, "skipped-grants" => []})

    invite.reload
    expect(invite).to be_accepted
    expect(invite.accepted_by).to eq(user)
  end

  it "is additive: a pre-existing grant survives" do
    FactoryBot.create(:resource_score_permission, user: user, country: "us", language: english)
    invite = FactoryBot.create(:user_invite, email: user.email, grants: {"mx" => ["*"]})

    accept(invite.token)

    expect(response).to have_http_status(:ok)
    expect(user.resource_score_grants).to eq({"us" => ["en"], "mx" => ["*"]})
  end

  it "is idempotent for a grant the user already holds" do
    FactoryBot.create(:resource_score_permission, :all_languages, user: user, country: "us")
    invite = FactoryBot.create(:user_invite, email: user.email, grants: {"us" => ["*"]})

    expect { accept(invite.token) }.not_to change { user.resource_score_permissions.count }
    expect(response).to have_http_status(:ok)
  end

  it "refuses a caller the invite is not addressed to, without naming the invited email" do
    invite = FactoryBot.create(:user_invite, email: "invited@partner.org")

    accept(invite.token)

    expect(response).to have_http_status(:forbidden)
    expect(JSON.parse(response.body)["errors"].first["detail"]).to start_with("That invitation is for a different account.")
    expect(response.body).not_to include("invited@partner.org")
    expect(user.resource_score_permissions).to be_empty
    expect(invite.reload).to be_pending
  end

  it "lets the same link work once an admin corrects the invited email" do
    invite = FactoryBot.create(:user_invite, email: "typo@partner.org")
    accept(invite.token)
    expect(response).to have_http_status(:forbidden)

    invite.update!(email: user.email)
    accept(invite.token)

    expect(response).to have_http_status(:ok)
  end

  it "promotes to admin when the invite says so" do
    invite = FactoryBot.create(:user_invite, :superadmin, email: user.email)

    accept(invite.token)

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"]["attributes"]["admin"]).to be true
    expect(user.reload.admin).to be true
  end

  it "never demotes an existing admin" do
    admin = FactoryBot.create(:user, admin: true)
    invite = FactoryBot.create(:user_invite, email: admin.email, admin: false)

    accept(invite.token, as: admin)

    expect(response).to have_http_status(:ok)
    expect(admin.reload.admin).to be true
  end

  it "refuses a second use of the same token" do
    invite = FactoryBot.create(:user_invite, email: user.email)
    accept(invite.token)
    other = FactoryBot.create(:user)

    accept(invite.token, as: other)

    expect(response).to have_http_status(:conflict)
    expect(JSON.parse(response.body)["errors"].first).to eq({"detail" => "That invitation has already been used."})
    expect(other.resource_score_permissions).to be_empty
  end

  it "refuses an expired invite" do
    invite = FactoryBot.create(:user_invite, :expired, email: user.email)

    accept(invite.token)

    expect(response).to have_http_status(:gone)
    expect(JSON.parse(response.body)["errors"].first).to eq({"detail" => "That invitation expired on #{invite.expires_at.to_date}."})
    expect(user.resource_score_permissions).to be_empty
  end

  it "404s an unknown token" do
    accept("not-a-real-token")

    expect(response).to have_http_status(:not_found)
    expect(JSON.parse(response.body)["errors"].first).to eq({"detail" => "That invitation link is not valid."})
  end

  # The controller pre-checks state, but accept! re-checks under a row lock. These
  # are the answers when a concurrent redemption changes the invite in between.
  it "answers 409 when the invite is used between the pre-check and the lock" do
    invite = FactoryBot.create(:user_invite, email: user.email)
    allow_any_instance_of(UserInvite).to receive(:accept!).and_raise(UserInvite::AlreadyAccepted)

    accept(invite.token)

    expect(response).to have_http_status(:conflict)
    expect(JSON.parse(response.body)["errors"].first).to eq({"detail" => "That invitation has already been used."})
  end

  it "answers 410 when the invite expires between the pre-check and the lock" do
    invite = FactoryBot.create(:user_invite, email: user.email)
    allow_any_instance_of(UserInvite).to receive(:accept!).and_raise(UserInvite::Expired)

    accept(invite.token)

    expect(response).to have_http_status(:gone)
    expect(JSON.parse(response.body)["errors"].first).to eq({"detail" => "That invitation has expired."})
  end

  it "reports a language that disappeared after the invite was created" do
    invite = FactoryBot.create(:user_invite, email: user.email, grants: {"mx" => ["*"]})
    invite.update_column(:grants, {"us" => ["zz"], "mx" => ["*"]})

    accept(invite.token)

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["meta"]["skipped-grants"]).to eq(["us/zz"])
    expect(user.resource_score_grants).to eq({"mx" => ["*"]})
  end

  it "does not let an old token work after a resend" do
    invite = FactoryBot.create(:user_invite, email: user.email)
    old_token = invite.token
    invite.resend!

    accept(old_token)

    expect(response).to have_http_status(:not_found)

    accept(invite.token)

    expect(response).to have_http_status(:ok)
  end
end
