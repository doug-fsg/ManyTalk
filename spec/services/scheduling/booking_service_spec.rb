# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::BookingService do
  let(:account) { create(:account) }
  let(:calendar) { create(:appointment_calendar, account: account) }
  let(:contact) { create(:contact, account: account) }
  let(:starts_at) { next_weekday_slot }

  def next_weekday_slot
    zone = calendar.zone
    date = zone.today + 2.days
    date += 1.day while date.saturday? || date.sunday?
    zone.local(date.year, date.month, date.day, 10, 0)
  end

  describe '#create' do
    it 'creates a confirmed booking' do
      booking = described_class.new(calendar: calendar, contact: contact, starts_at: starts_at).create

      expect(booking).to be_persisted
      expect(booking.status).to eq('confirmed')
      expect(booking.account_id).to eq(account.id)
      expect(booking.ends_at).to eq(starts_at + calendar.slot_duration_minutes.minutes)
    end

    it 'rejects contact from another account' do
      other_contact = create(:contact, account: create(:account))

      expect do
        described_class.new(calendar: calendar, contact: other_contact, starts_at: starts_at).create
      end.to raise_error(Scheduling::BookingService::Error) { |error| expect(error.code).to eq(:account_mismatch) }
    end

    it 'is idempotent for the same source message' do
      conversation = create(:conversation, account: account, contact: contact)
      message = create(:message, conversation: conversation, account: account, inbox: conversation.inbox)

      first = described_class.new(
        calendar: calendar, contact: contact, starts_at: starts_at, source_message: message
      ).create
      second = described_class.new(
        calendar: calendar, contact: contact, starts_at: starts_at, source_message: message
      ).create

      expect(second.id).to eq(first.id)
      expect(AppointmentBooking.confirmed.count).to eq(1)
    end

    it 'allows only one winner when two threads take the last slot' do
      calendar.update!(settings: calendar.settings.merge('max_bookings_per_slot' => 1))
      other_contact = create(:contact, account: account)
      results = []
      errors = []

      threads = [contact, other_contact].map do |thread_contact|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            results << described_class.new(calendar: calendar, contact: thread_contact, starts_at: starts_at).create
          rescue Scheduling::BookingService::Error => e
            errors << e
          end
        end
      end
      threads.each(&:join)

      expect(results.size).to eq(1)
      expect(errors.size).to eq(1)
      expect(errors.first.code).to eq(:slot_full).or eq(:slot_unavailable)
      expect(AppointmentBooking.confirmed.where(starts_at: starts_at).count).to eq(1)
    end
  end

  describe '#cancel' do
    it 'cancels a confirmed booking' do
      booking = create(:appointment_booking, appointment_calendar: calendar, contact: contact, starts_at: starts_at)

      described_class.new(calendar: calendar, contact: contact, booking: booking).cancel

      expect(booking.reload.status).to eq('cancelled')
    end
  end
end
