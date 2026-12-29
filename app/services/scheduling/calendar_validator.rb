# frozen_string_literal: true

module Scheduling
  class CalendarValidator
    INTEGER_KEYS = AppointmentCalendar::DEFAULT_SETTINGS.keys.freeze
    LIMITS = {
      'slot_interval_minutes' => (5..240),
      'slot_duration_minutes' => (5..480),
      'max_bookings_per_slot' => (1..50),
      'min_advance_minutes' => (0..10_080),
      'max_advance_days' => (1..90)
    }.freeze

    def self.normalize(raw)
      source = (raw || {}).stringify_keys
      AppointmentCalendar::DEFAULT_SETTINGS.merge(
        INTEGER_KEYS.index_with do |key|
          value = source[key]
          parsed = value.present? ? value.to_i : AppointmentCalendar::DEFAULT_SETTINGS[key]
          range = LIMITS[key]
          parsed.clamp(range.min, range.max)
        end
      )
    end
  end
end
