# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_calendar_inbox do
    appointment_calendar
    inbox { association :inbox, account: appointment_calendar.account }
  end
end
