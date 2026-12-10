# frozen_string_literal: true

require "rails_helper"

describe "Users update", type: :request do
  let(:admin) { FactoryBot.create(:user, admin: true) }
  let(:editor) { FactoryBot.create(:user, admin: false) }
  let(:subject_user) { FactoryBot.create(:user, admin: false, first_name: "Before", last_name: "Change") }

  def headers_for(user)
    {
      "Accept" => "application/vnd.api+json",
      "Content-Type" => "application/vnd.api+json",
      "Authorization" => AuthToken.encode({user_id: user.id})
    }
  end

  def body(attributes)
    {data: {attributes: attributes}}.to_json
  end

  describe "authorization of the subject" do
    it "lets an admin update another user" do
      patch "/users/#{subject_user.id}",
        params: body("given-name" => "After"), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(subject_user.reload.first_name).to eq("After")
    end

    it "refuses a non-admin acting on someone else" do
      patch "/users/#{subject_user.id}",
        params: body("given-name" => "After"), headers: headers_for(editor)

      expect(response).to have_http_status(:forbidden)
      expect(subject_user.reload.first_name).to eq("Before")
    end

    it "lets an admin delete another user" do
      target = subject_user

      delete "/users/#{target.id}", headers: headers_for(admin)

      expect(response).to have_http_status(:no_content)
      expect(User.exists?(target.id)).to be(false)
    end
  end

  describe "writable columns" do
    it "writes the real columns, not just the attr-* bag" do
      patch "/users/#{subject_user.id}",
        params: body(
          "given-name" => "New",
          "family-name" => "Name",
          "email" => "new@example.com",
          "attr-something" => "kept"
        ),
        headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      subject_user.reload
      expect(subject_user.first_name).to eq("New")
      expect(subject_user.last_name).to eq("Name")
      expect(subject_user.email).to eq("new@example.com")
      expect(subject_user.user_attributes.find_by(key: "something").value).to eq("kept")
    end

    it "ignores a non-admin changing their own email, and saves the rest" do
      original = editor.email

      patch "/users/me",
        params: body("email" => "new@example.com", "given-name" => "New", "attr-something" => "kept"),
        headers: headers_for(editor)

      expect(response).to have_http_status(:ok)
      editor.reload
      expect(editor.email).to eq(original)
      expect(editor.first_name).to eq("New")
      expect(editor.user_attributes.find_by(key: "something").value).to eq("kept")
    end

    it "leaves omitted columns alone rather than nulling them" do
      patch "/users/#{subject_user.id}",
        params: body("given-name" => "OnlyFirst"), headers: headers_for(admin)

      expect(subject_user.reload.last_name).to eq("Change")
    end

    it "returns 422 rather than 500 when the record is invalid" do
      patch "/users/#{subject_user.id}",
        params: body("email" => ""), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "the admin flag" do
    it "lets an admin grant admin to someone else" do
      patch "/users/#{subject_user.id}",
        params: body("admin" => true), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(subject_user.reload.admin).to be(true)
    end

    # A non-admin may PATCH their own record, so the flag must not be writable
    # by them or self-promotion is one request away.
    it "ignores a non-admin trying to promote themselves" do
      patch "/users/#{editor.id}",
        params: body("given-name" => "Sneaky", "admin" => true),
        headers: headers_for(editor)

      expect(response).to have_http_status(:ok)
      editor.reload
      expect(editor.first_name).to eq("Sneaky")
      expect(editor.admin).to be(false)
    end
  end

  describe "the alias" do
    let(:alias_user) { FactoryBot.create(:user, :alias) }
    let(:new_alias) { {"uses-alias" => true, "alias-given-name" => "Sam", "alias-family-name" => "Stone"} }

    def error_detail = JSON.parse(response.body)["errors"].first["detail"]

    it "lets an admin turn it on, leaving the real name alone" do
      patch "/users/#{subject_user.id}", params: body(new_alias), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(subject_user.reload).to have_attributes(
        uses_alias: true, alias_first_name: "Sam", alias_last_name: "Stone",
        first_name: "Before", last_name: "Change"
      )
      expect(JSON.parse(response.body)["data"]["attributes"]).to include(new_alias.merge("email" => nil))
    end

    it "refuses to turn it on without both names" do
      [new_alias.except("alias-given-name"), new_alias.merge("alias-family-name" => " ")].each do |attributes|
        patch "/users/#{subject_user.id}", params: body(attributes), headers: headers_for(admin)

        expect(response).to have_http_status(:unprocessable_content)
        expect(error_detail).to include("needs a first and last name")
        expect(subject_user.reload.uses_alias).to be(false)
      end
    end

    it "lets an admin rename it, one name at a time" do
      patch "/users/#{alias_user.id}", params: body("alias-given-name" => "Sam"), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(alias_user.reload).to have_attributes(uses_alias: true, alias_first_name: "Sam", alias_last_name: "Rivers")
    end

    it "refuses to blank a name" do
      patch "/users/#{alias_user.id}", params: body("alias-given-name" => ""), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(alias_user.reload.alias_first_name).to eq("Alex")
    end

    it "refuses to turn it off, and writes nothing else from the request" do
      [false, "false", ""].each do |off|
        patch "/users/#{alias_user.id}",
          params: body("uses-alias" => off, "admin" => true), headers: headers_for(admin)

        expect(response).to have_http_status(:unprocessable_content)
        expect(error_detail).to include("cannot be removed")
        expect(alias_user.reload).to have_attributes(uses_alias: true, admin: false)
      end
    end

    it "refuses a blank uses-alias for a user without one" do
      patch "/users/#{subject_user.id}", params: body("uses-alias" => ""), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_detail).to include("true or false")
      expect(subject_user.reload.uses_alias).to be(false)
    end

    it "accepts uses-alias: false for a user without one" do
      patch "/users/#{subject_user.id}",
        params: body("uses-alias" => false, "given-name" => "After"), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(subject_user.reload).to have_attributes(uses_alias: false, first_name: "After")
    end

    it "does not block other edits to an alias user who has no alias name" do
      alias_user.update_columns(alias_first_name: nil, alias_last_name: nil)

      patch "/users/#{alias_user.id}", params: body("admin" => true), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(alias_user.reload.admin).to be(true)
    end

    it "ignores a non-admin setting their own" do
      patch "/users/#{editor.id}", params: body(new_alias), headers: headers_for(editor)

      expect(response).to have_http_status(:ok)
      expect(editor.reload).to have_attributes(uses_alias: false, alias_first_name: nil, alias_last_name: nil)
    end
  end

  describe "demoting an admin" do
    let!(:other_admin) { FactoryBot.create(:user, admin: true) }

    def error_detail = JSON.parse(response.body)["errors"].first["detail"]

    it "refuses an admin demoting themselves" do
      patch "/users/#{admin.id}",
        params: body("admin" => false, "given-name" => "Nope"), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_detail).to include("your own admin access")
      admin.reload
      expect(admin.admin).to be(true)
      expect(admin.first_name).not_to eq("Nope")
    end

    it "refuses a form-encoded false the same way" do
      patch "/users/#{admin.id}",
        params: body("admin" => "false"), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(admin.reload.admin).to be(true)
    end

    it "refuses demoting the last admin" do
      other_admin.update!(admin: false)

      patch "/users/#{admin.id}",
        params: body("admin" => false), headers: headers_for(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error_detail).to include("last remaining admin")
      expect(admin.reload.admin).to be(true)
    end

    it "allows demoting one of several other admins" do
      patch "/users/#{other_admin.id}",
        params: body("admin" => false), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(other_admin.reload.admin).to be(false)
    end

    it "does not block an admin editing themselves without touching the flag" do
      patch "/users/#{admin.id}",
        params: body("given-name" => "Renamed"), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
      expect(admin.reload.first_name).to eq("Renamed")
    end

    it "does not block re-sending admin: true to yourself" do
      patch "/users/#{admin.id}",
        params: body("admin" => true), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
    end

    it "leaves a non-admin's own update unchanged" do
      patch "/users/#{editor.id}",
        params: body("given-name" => "Me", "admin" => false), headers: headers_for(editor)

      expect(response).to have_http_status(:ok)
      expect(editor.reload.first_name).to eq("Me")
    end

    it "lets an admin send admin: false for a user who is not an admin" do
      patch "/users/#{subject_user.id}",
        params: body("admin" => false), headers: headers_for(admin)

      expect(response).to have_http_status(:ok)
    end
  end
end
