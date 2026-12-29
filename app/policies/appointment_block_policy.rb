# frozen_string_literal: true

class AppointmentBlockPolicy < ApplicationPolicy
  def index?
    calendar_visible?
  end

  def create?
    administrator?
  end

  def destroy?
    administrator?
  end

  private

  def administrator?
    account_user&.administrator?
  end

  def calendar_visible?
    calendar = record.is_a?(AppointmentCalendar) ? record : record.appointment_calendar
    AppointmentCalendarPolicy.new(user_context, calendar).show?
  end
end
