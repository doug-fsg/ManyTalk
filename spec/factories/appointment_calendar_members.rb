# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_calendar_member do
    appointment_calendar
    user { association :user, account: appointment_calendar.account }
  end
end
