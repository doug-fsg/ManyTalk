# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_bookings
#
#  id                      :bigint           not null, primary key
#  ends_at                 :datetime         not null
#  metadata                :jsonb            not null
#  starts_at               :datetime         not null
#  status                  :string           default("confirmed"), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  appointment_calendar_id :bigint           not null
#  contact_id              :bigint           not null
#  conversation_id         :bigint
#  source_message_id       :bigint
#  workflow_enrollment_id  :bigint
#
# Indexes
#
#  idx_appt_bookings_account_contact_status_start          (account_id,contact_id,status,starts_at)
#  idx_appt_bookings_confirmed_slot                        (appointment_calendar_id,starts_at) WHERE ((status)::text = 'confirmed'::text)
#  idx_appt_bookings_on_calendar_id                        (appointment_calendar_id)
#  idx_appt_bookings_source_message                        (source_message_id) UNIQUE WHERE (source_message_id IS NOT NULL)
#  idx_appt_bookings_unique_contact_slot                   (appointment_calendar_id,contact_id,starts_at) UNIQUE WHERE ((status)::text = 'confirmed'::text)
#  index_appointment_bookings_on_account_id                (account_id)
#  index_appointment_bookings_on_account_id_and_starts_at  (account_id,starts_at)
#  index_appointment_bookings_on_contact_id                (contact_id)
#  index_appointment_bookings_on_conversation_id           (conversation_id)
#  index_appointment_bookings_on_workflow_enrollment_id    (workflow_enrollment_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (appointment_calendar_id => appointment_calendars.id)
#  fk_rails_...  (contact_id => contacts.id)
#  fk_rails_...  (conversation_id => conversations.id)
#  fk_rails_...  (source_message_id => messages.id)
#  fk_rails_...  (workflow_enrollment_id => workflow_enrollments.id)
#
class AppointmentBooking < ApplicationRecord
  STATUSES = %w[confirmed cancelled].freeze

  belongs_to :appointment_calendar
  belongs_to :account
  belongs_to :contact
  belongs_to :conversation, optional: true
  belongs_to :workflow_enrollment, optional: true
  belongs_to :source_message, class_name: 'Message', optional: true

  validates :starts_at, :ends_at, presence: true
  validates :status, inclusion: { in: STATUSES }
  validate :ends_after_starts
  validate :account_consistency

  before_validation :assign_account_from_calendar

  scope :confirmed, -> { where(status: 'confirmed') }
  scope :cancelled, -> { where(status: 'cancelled') }
  scope :upcoming, -> { confirmed.where('starts_at >= ?', Time.current) }
  scope :for_account, ->(account_id) { where(account_id: account_id) }

  def confirmed?
    status == 'confirmed'
  end

  def cancelled?
    status == 'cancelled'
  end

  private

  def assign_account_from_calendar
    self.account_id ||= appointment_calendar&.account_id
  end

  def ends_after_starts
    return if starts_at.blank? || ends_at.blank?
    return if ends_at > starts_at

    errors.add(:ends_at, 'must be after starts_at')
  end

  def account_consistency
    return if appointment_calendar.blank? || contact.blank?

    if appointment_calendar.account_id != contact.account_id
      errors.add(:account_id, 'must match calendar and contact')
    end
    if account_id.present? && appointment_calendar.account_id != account_id
      errors.add(:account_id, 'must match calendar')
    end
    if conversation.present? && conversation.account_id != appointment_calendar.account_id
      errors.add(:conversation_id, 'must belong to the same account')
    end
  end
end
