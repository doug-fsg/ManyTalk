# frozen_string_literal: true

class AppointmentBookingPolicy < ApplicationPolicy
  class Scope < ApplicationPolicy::Scope
    def resolve
      Scheduling::PermissionScope.new(
        account: account,
        user: user,
        account_user: account_user
      ).bookings
    end
  end

  def index?
    account_member?
  end

  def show?
    account_member? && calendar_visible?
  end

  def create?
    account_member?
  end

  def update?
    show?
  end

  def destroy?
    show?
  end

  def cancel?
    show?
  end

  def reschedule?
    show?
  end

  private

  def account_member?
    account_user.present?
  end

  def calendar_visible?
    calendar = record.appointment_calendar
    return false if calendar.blank?
    return true if account_user&.administrator?
    return true if calendar.visibility == 'account'

    calendar.appointment_calendar_members.exists?(user_id: user.id)
  end
end
