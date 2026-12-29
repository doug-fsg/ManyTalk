# frozen_string_literal: true

module Scheduling
  class PermissionScope
    pattr_initialize [:account!, :user!, :account_user]

    def calendars
      base = account.appointment_calendars
      return base if administrator?

      member_ids = AppointmentCalendarMember.where(user_id: user.id).select(:appointment_calendar_id)
      base.where(visibility: 'account').or(base.where(id: member_ids))
    end

    def bookings
      account.appointment_bookings.where(appointment_calendar_id: calendars.select(:id))
    end

    private

    def administrator?
      account_user&.administrator? || user.account_users.find_by(account_id: account.id)&.administrator?
    end
  end
end
