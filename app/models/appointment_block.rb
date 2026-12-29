# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_blocks
#
#  id                      :bigint           not null, primary key
#  ends_at                 :datetime         not null
#  reason                  :string
#  starts_at               :datetime         not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  appointment_calendar_id :bigint           not null
#
# Indexes
#
#  idx_appt_blocks_on_calendar_id     (appointment_calendar_id)
#  idx_appt_blocks_on_calendar_range  (appointment_calendar_id,starts_at,ends_at)
#
# Foreign Keys
#
#  fk_rails_...  (appointment_calendar_id => appointment_calendars.id)
#
class AppointmentBlock < ApplicationRecord
  belongs_to :appointment_calendar

  validates :starts_at, :ends_at, presence: true
  validate :ends_after_starts

  scope :overlapping, ->(range_start, range_end) { where('starts_at < ? AND ends_at > ?', range_end, range_start) }

  private

  def ends_after_starts
    return if starts_at.blank? || ends_at.blank?
    return if ends_at > starts_at

    errors.add(:ends_at, 'must be after starts_at')
  end
end
