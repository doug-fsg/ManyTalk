# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_calendar_hour do
    appointment_calendar
    account { appointment_calendar.account }
    day_of_week { 1 }
    closed_all_day { false }
    open_all_day { false }
    open_hour { 9 }
    open_minutes { 0 }
    close_hour { 18 }
    close_minutes { 0 }
  end
end
