# frozen_string_literal: true

module Scheduling
  class AvailabilityQuery
    MAX_DATES_IN_LIST = 10
    MAX_TIMES_IN_LIST = 10

    pattr_initialize [:calendar!, :from, :to]

    def dates_with_availability(limit: MAX_DATES_IN_LIST)
      window_dates.filter_map do |date|
        slots = available_slots_on(date)
        next if slots.empty?

        { date: date, slots_count: slots.size }
      end.first(limit)
    end

    def available_slots_on(date)
      date = date.to_date
      return [] unless date_in_window?(date)

      candidates = SlotGenerator.new(calendar: calendar, date: date).slots
      return [] if candidates.empty?

      counts = confirmed_counts_for_day(date)
      blocks = overlapping_blocks_for_day(date)
      min_start = Time.current + calendar.min_advance_minutes.minutes
      capacity = calendar.max_bookings_per_slot
      duration = calendar.slot_duration_minutes.minutes

      candidates.filter_map do |starts_at|
        next if starts_at < min_start
        next if blocked?(starts_at, starts_at + duration, blocks)

        remaining = capacity - counts[starts_at.to_i].to_i
        next if remaining <= 0

        { starts_at: starts_at, remaining: remaining }
      end
    end

    def slot_available?(starts_at)
      starts_at = starts_at.in_time_zone(calendar.zone)
      available_slots_on(starts_at.to_date).any? { |slot| slot[:starts_at].to_i == starts_at.to_i }
    end

    private

    def window_start
      @window_start ||= (from.presence || Time.current).in_time_zone(calendar.zone).to_date
    end

    def window_end
      max_date = Time.current.in_time_zone(calendar.zone).to_date + calendar.max_advance_days
      requested = to.present? ? to.in_time_zone(calendar.zone).to_date : max_date
      @window_end ||= [requested, max_date].min
    end

    def window_dates
      (window_start..window_end).to_a
    end

    def date_in_window?(date)
      today = Time.current.in_time_zone(calendar.zone).to_date
      date >= today && date <= (today + calendar.max_advance_days)
    end

    def confirmed_counts_for_day(date)
      zone = calendar.zone
      day_start = zone.local(date.year, date.month, date.day).beginning_of_day
      day_end = day_start.end_of_day

      calendar.appointment_bookings.confirmed
              .where(starts_at: day_start..day_end)
              .group(:starts_at)
              .count
              .transform_keys { |time| time.to_i }
    end

    def overlapping_blocks_for_day(date)
      zone = calendar.zone
      day_start = zone.local(date.year, date.month, date.day).beginning_of_day
      day_end = day_start.end_of_day
      calendar.appointment_blocks.overlapping(day_start, day_end).to_a
    end

    def blocked?(starts_at, ends_at, blocks)
      blocks.any? { |block| block.starts_at < ends_at && block.ends_at > starts_at }
    end
  end
end
