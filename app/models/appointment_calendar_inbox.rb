# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_calendar_inboxes
#
#  id                      :bigint           not null, primary key
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  appointment_calendar_id :bigint           not null
#  inbox_id                :bigint           not null
#
# Indexes
#
#  idx_appt_cal_inboxes_on_calendar_id             (appointment_calendar_id)
#  idx_appt_cal_inboxes_unique                     (appointment_calendar_id,inbox_id) UNIQUE
#  index_appointment_calendar_inboxes_on_inbox_id  (inbox_id)
#
# Foreign Keys
#
#  fk_rails_...  (appointment_calendar_id => appointment_calendars.id)
#  fk_rails_...  (inbox_id => inboxes.id)
#
class AppointmentCalendarInbox < ApplicationRecord
  belongs_to :appointment_calendar
  belongs_to :inbox

  validates :inbox_id, uniqueness: { scope: :appointment_calendar_id }
  validate :inbox_belongs_to_same_account

  private

  def inbox_belongs_to_same_account
    return if inbox.blank? || appointment_calendar.blank?
    return if inbox.account_id == appointment_calendar.account_id

    errors.add(:inbox_id, 'must belong to the same account')
  end
end
