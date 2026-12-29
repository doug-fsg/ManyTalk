# frozen_string_literal: true

module Scheduling
  class SlotGenerator
    pattr_initialize [:calendar!, :date!]

    def slots
      hour = calendar.appointment_calendar_hours.find { |h| h.day_of_week == date.wday }
      return [] if hour.blank? || hour.closed_all_day?

      zone = calendar.zone
      day_start = zone.local(date.year, date.month, date.day, hour.open_hour, hour.open_minutes)
      day_end = zone.local(date.year, date.month, date.day, hour.close_hour, hour.close_minutes)
      interval = calendar.slot_interval_minutes.minutes
      duration = calendar.slot_duration_minutes.minutes

      result = []
      cursor = day_start
      while cursor + duration <= day_end
        result << cursor
        cursor += interval
      end
      result
    end
  end
end
