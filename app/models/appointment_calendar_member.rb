# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_calendar_members
#
#  id                      :bigint           not null, primary key
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  appointment_calendar_id :bigint           not null
#  user_id                 :bigint           not null
#
# Indexes
#
#  idx_appt_cal_members_on_calendar_id            (appointment_calendar_id)
#  idx_appt_cal_members_unique                    (appointment_calendar_id,user_id) UNIQUE
#  index_appointment_calendar_members_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (appointment_calendar_id => appointment_calendars.id)
#  fk_rails_...  (user_id => users.id)
#
class AppointmentCalendarMember < ApplicationRecord
  belongs_to :appointment_calendar
  belongs_to :user

  validates :user_id, uniqueness: { scope: :appointment_calendar_id }
  validate :user_belongs_to_same_account

  private

  def user_belongs_to_same_account
    return if user.blank? || appointment_calendar.blank?
    return if user.account_users.exists?(account_id: appointment_calendar.account_id)

    errors.add(:user_id, 'must belong to the same account')
  end
end
