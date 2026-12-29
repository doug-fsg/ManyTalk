# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_booking do
    appointment_calendar
    account { appointment_calendar.account }
    contact { association :contact, account: appointment_calendar.account }
    starts_at { 2.days.from_now.change(hour: 10, min: 0) }
    ends_at { starts_at + 30.minutes }
    status { 'confirmed' }
    metadata { {} }
  end
end
