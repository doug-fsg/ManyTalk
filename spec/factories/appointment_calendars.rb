# frozen_string_literal: true

FactoryBot.define do
  factory :appointment_calendar do
    account
    sequence(:name) { |n| "Tipo de horário #{n}" }
    timezone { 'America/Sao_Paulo' }
    status { 'active' }
    visibility { 'account' }
    settings { AppointmentCalendar::DEFAULT_SETTINGS }

    after(:create) do |calendar|
      next if calendar.appointment_calendar_hours.exists?

      (0..6).each do |day|
        weekday = day.between?(1, 5)
        calendar.appointment_calendar_hours.create!(
          account: calendar.account,
          day_of_week: day,
          closed_all_day: !weekday,
          open_all_day: false,
          open_hour: weekday ? 9 : nil,
          open_minutes: weekday ? 0 : nil,
          close_hour: weekday ? 18 : nil,
          close_minutes: weekday ? 0 : nil
        )
      end
    end

    trait :restricted do
      visibility { 'restricted' }
    end

    trait :inactive do
      status { 'inactive' }
    end
  end
end
