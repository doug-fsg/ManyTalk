# frozen_string_literal: true

class AppointmentCalendarPolicy < ApplicationPolicy
  class Scope < ApplicationPolicy::Scope
    def resolve
      Scheduling::PermissionScope.new(
        account: account,
        user: user,
        account_user: account_user
      ).calendars
    end
  end

  def index?
    account_member?
  end

  def show?
    account_member? && visible?
  end

  def create?
    administrator?
  end

  def update?
    administrator?
  end

  def destroy?
    administrator?
  end

  def availability?
    show?
  end

  private

  def account_member?
    account_user.present?
  end

  def administrator?
    account_user&.administrator?
  end

  def visible?
    return true if administrator?
    return true if record.visibility == 'account'

    record.appointment_calendar_members.exists?(user_id: user.id)
  end
end
