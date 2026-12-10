FactoryBot.define do
  factory :user do
    first_name { "Wonder" }
    last_name { "Woman" }
    sequence :email do |n|
      "diana#{n}@themyscira.pi"
    end
    sso_guid { SecureRandom.uuid }

    trait :alias do
      uses_alias { true }
      alias_first_name { "Alex" }
      alias_last_name { "Rivers" }
    end
  end
end
