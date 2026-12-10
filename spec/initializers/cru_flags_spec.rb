require "rails_helper"

RSpec.describe "cru-flags feature flags" do
  # Bundler requires a gem by its own name, and cru-flags loads only through the shim for that name.
  # Without the gem's Railtie initializer, Flipper is never wired to the flag service.
  it "registers the gem's Railtie initializer with the app" do
    expect(Rails.application.initializers.map(&:name)).to include("cru_flags.flipper")
  end

  # Outside the test env Flipper is read-only here. In the test env Flipper's engine loads
  # flipper/test_help, which gives each spec an in-memory adapter, so a spec can turn a flag on.
  it "lets a spec turn a flag on" do
    expect(Flipper.enabled?(:cru_flags_spec_example)).to be(false)

    Flipper.enable(:cru_flags_spec_example)

    expect(Flipper.enabled?(:cru_flags_spec_example)).to be(true)
  end
end
