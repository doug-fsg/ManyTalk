# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_block do
    appointment_calendar
    starts_at { 1.day.from_now.change(hour: 12) }
    ends_at { 1.day.from_now.change(hour: 13) }
    reason { 'Bloqueio' }
  end
end
