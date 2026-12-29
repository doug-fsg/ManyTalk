# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::AvailabilityQuery do
  let(:account) { create(:account) }
  let(:calendar) { create(:appointment_calendar, account: account) }

  describe '#available_slots_on' do
    it 'returns weekday slots inside business hours' do
      zone = calendar.zone
      date = zone.today + 2.days
      date += 1.day while date.saturday? || date.sunday?

      slots = described_class.new(calendar: calendar).available_slots_on(date)

      expect(slots).not_to be_empty
      expect(slots.first[:starts_at].hour).to be >= 9
    end

    it 'respects America/Sao_Paulo around midnight' do
      calendar.update!(timezone: 'America/Sao_Paulo')
      zone = ActiveSupport::TimeZone['America/Sao_Paulo']
      date = zone.today + 2.days
      date += 1.day while date.saturday? || date.sunday?

      slots = described_class.new(calendar: calendar).available_slots_on(date)
      starts = slots.map { |slot| slot[:starts_at] }

      expect(starts).to all(satisfy { |time| time.time_zone.name == 'America/Sao_Paulo' || time.utc_offset == zone.utc_offset })
      expect(starts.map(&:to_date).uniq).to eq([date])
    end

    it 'hides a slot after capacity is reached' do
      zone = calendar.zone
      date = zone.today + 2.days
      date += 1.day while date.saturday? || date.sunday?
      starts_at = zone.local(date.year, date.month, date.day, 10, 0)
      create(:appointment_booking, appointment_calendar: calendar, starts_at: starts_at, ends_at: starts_at + 30.minutes)

      slots = described_class.new(calendar: calendar).available_slots_on(date)

      expect(slots.map { |slot| slot[:starts_at].to_i }).not_to include(starts_at.to_i)
    end
  end
end
