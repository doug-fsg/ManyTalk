# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_calendar_hours
#
#  id                      :bigint           not null, primary key
#  close_hour              :integer
#  close_minutes           :integer
#  closed_all_day          :boolean          default(FALSE), not null
#  day_of_week             :integer          not null
#  open_all_day            :boolean          default(FALSE), not null
#  open_hour               :integer
#  open_minutes            :integer
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  appointment_calendar_id :bigint           not null
#
# Indexes
#
#  idx_appt_cal_hours_on_calendar_and_dow          (appointment_calendar_id,day_of_week) UNIQUE
#  idx_appt_cal_hours_on_calendar_id               (appointment_calendar_id)
#  index_appointment_calendar_hours_on_account_id  (account_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (appointment_calendar_id => appointment_calendars.id)
#
class AppointmentCalendarHour < ApplicationRecord
  belongs_to :appointment_calendar
  belongs_to :account

  before_validation :ensure_open_all_day_hours
  before_validation :assign_account

  validates :day_of_week, inclusion: { in: 0..6 }
  validates :day_of_week, uniqueness: { scope: :appointment_calendar_id }
  validates :open_hour, :open_minutes, :close_hour, :close_minutes, presence: true, unless: :closed_all_day?
  validates :open_hour, :close_hour, inclusion: 0..23, unless: :closed_all_day?
  validates :open_minutes, :close_minutes, inclusion: 0..59, unless: :closed_all_day?
  validate :close_after_open, unless: :closed_all_day?
  validate :open_all_day_and_closed_all_day

  private

  def assign_account
    self.account_id ||= appointment_calendar&.account_id
  end

  def ensure_open_all_day_hours
    return unless open_all_day?

    self.open_hour = 0
    self.open_minutes = 0
    self.close_hour = 23
    self.close_minutes = 59
    self.closed_all_day = false
  end

  def close_after_open
    return if open_hour.blank? || close_hour.blank?

    open_total = (open_hour * 60) + open_minutes.to_i
    close_total = (close_hour * 60) + close_minutes.to_i
    return if close_total > open_total

    errors.add(:close_hour, 'must be after open time')
  end

  def open_all_day_and_closed_all_day
    return unless open_all_day? && closed_all_day?

    errors.add(:base, 'cannot be open all day and closed all day')
  end
end
