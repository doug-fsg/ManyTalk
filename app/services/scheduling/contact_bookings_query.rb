# frozen_string_literal: true

module Scheduling
  class ContactBookingsQuery
    pattr_initialize [:account!, :contact!, :calendar]

    def upcoming
      scope = account.appointment_bookings.upcoming.where(contact_id: contact.id).includes(:appointment_calendar)
      scope = scope.where(appointment_calendar_id: calendar.id) if calendar.present?
      scope.order(:starts_at)
    end
  end
end
