# frozen_string_literal: true

module Scheduling
  class BookingService
    class Error < StandardError
      attr_reader :code

      def initialize(code, message = nil)
        @code = code
        super(message || code.to_s)
      end
    end

    pattr_initialize [:calendar!, :contact!, :starts_at, :conversation, :enrollment, :source_message, :booking]

    def create
      raise Error.new(:inactive_calendar) unless calendar.active?
      raise Error.new(:account_mismatch) unless same_account?

      if source_message.present?
        existing = AppointmentBooking.find_by(source_message_id: source_message.id)
        return existing if existing.present?
      end

      instant = parse_starts_at
      with_slot_lock(instant) do
        ensure_slot_available!(instant)
        persist_booking!(instant)
      end
    rescue ActiveRecord::RecordNotUnique
      existing = find_duplicate(instant)
      return existing if existing.present?

      raise Error.new(:slot_full)
    end

    def cancel
      raise Error.new(:not_found) if booking.blank?
      raise Error.new(:already_cancelled) if booking.cancelled?

      booking.update!(status: 'cancelled')
      booking
    end

    def reschedule
      raise Error.new(:not_found) if booking.blank?
      raise Error.new(:already_cancelled) if booking.cancelled?

      instant = parse_starts_at
      with_slot_lock(instant) do
        booking.update!(status: 'cancelled')
        ensure_slot_available!(instant)
        persist_booking!(instant)
      end
    rescue ActiveRecord::RecordNotUnique
      raise Error.new(:slot_full)
    end

    private

    def same_account?
      calendar.account_id == contact.account_id &&
        (conversation.blank? || conversation.account_id == calendar.account_id)
    end

    def parse_starts_at
      raise Error.new(:invalid_slot) if starts_at.blank?

      starts_at.is_a?(Time) || starts_at.is_a?(ActiveSupport::TimeWithZone) ? starts_at : Time.zone.parse(starts_at.to_s)
    end

    def with_slot_lock(instant)
      AppointmentBooking.transaction do
        lock_slot!(instant)
        yield
      end
    end

    def lock_slot!(instant)
      calendar_key = calendar.id.to_i
      slot_key = instant.to_i
      AppointmentBooking.connection.execute(
        ActiveRecord::Base.sanitize_sql_array(['SELECT pg_advisory_xact_lock(?, ?)', calendar_key, slot_key])
      )
    end

    def ensure_slot_available!(instant)
      query = AvailabilityQuery.new(calendar: calendar)
      raise Error.new(:slot_unavailable) unless query.slot_available?(instant)

      confirmed = calendar.appointment_bookings.confirmed.where(starts_at: instant).count
      raise Error.new(:slot_full) if confirmed >= calendar.max_bookings_per_slot

      duplicate = calendar.appointment_bookings.confirmed.find_by(contact_id: contact.id, starts_at: instant)
      raise Error.new(:already_booked) if duplicate.present?
    end

    def persist_booking!(instant)
      calendar.appointment_bookings.create!(
        account_id: calendar.account_id,
        contact: contact,
        conversation: conversation,
        workflow_enrollment: enrollment,
        source_message: source_message,
        starts_at: instant,
        ends_at: instant + calendar.slot_duration_minutes.minutes,
        status: 'confirmed'
      )
    end

    def find_duplicate(instant)
      return if instant.blank?

      calendar.appointment_bookings.confirmed.find_by(contact_id: contact.id, starts_at: instant)
    end
  end
end
