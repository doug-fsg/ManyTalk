# frozen_string_literal: true

# == Schema Information
#
# Table name: appointment_calendars
#
#  id         :bigint           not null, primary key
#  name       :string           not null
#  settings   :jsonb            not null
#  status     :string           default("active"), not null
#  timezone   :string           default("America/Sao_Paulo"), not null
#  visibility :string           default("account"), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint           not null
#
# Indexes
#
#  index_appointment_calendars_on_account_id             (account_id)
#  index_appointment_calendars_on_account_id_and_name    (account_id,name)
#  index_appointment_calendars_on_account_id_and_status  (account_id,status)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
class AppointmentCalendar < ApplicationRecord
  STATUSES = %w[active inactive].freeze
  VISIBILITIES = %w[account restricted].freeze
  DEFAULT_SETTINGS = {
    'slot_interval_minutes' => 30,
    'slot_duration_minutes' => 30,
    'max_bookings_per_slot' => 1,
    'min_advance_minutes' => 60,
    'max_advance_days' => 14
  }.freeze

  belongs_to :account
  has_many :appointment_calendar_hours, dependent: :destroy
  has_many :appointment_calendar_inboxes, dependent: :destroy
  has_many :inboxes, through: :appointment_calendar_inboxes
  has_many :appointment_calendar_members, dependent: :destroy
  has_many :members, through: :appointment_calendar_members, source: :user
  has_many :appointment_blocks, dependent: :destroy
  has_many :appointment_bookings, dependent: :restrict_with_error

  validates :name, presence: true
  validates :timezone, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :visibility, inclusion: { in: VISIBILITIES }
  validate :timezone_must_be_valid

  before_validation :normalize_settings

  scope :active, -> { where(status: 'active') }
  scope :for_account, ->(account_id) { where(account_id: account_id) }

  def slot_interval_minutes
    settings_value('slot_interval_minutes')
  end

  def slot_duration_minutes
    settings_value('slot_duration_minutes')
  end

  def max_bookings_per_slot
    settings_value('max_bookings_per_slot')
  end

  def min_advance_minutes
    settings_value('min_advance_minutes')
  end

  def max_advance_days
    settings_value('max_advance_days')
  end

  def zone
    ActiveSupport::TimeZone[timezone] || Time.zone
  end

  def restricted?
    visibility == 'restricted'
  end

  def active?
    status == 'active'
  end

  def available_for_inbox?(inbox_id)
    return true if appointment_calendar_inboxes.empty?

    appointment_calendar_inboxes.exists?(inbox_id: inbox_id)
  end

  def future_confirmed_bookings?
    appointment_bookings.confirmed.where('starts_at >= ?', Time.current).exists?
  end

  private

  def settings_value(key)
    (settings || {}).fetch(key, DEFAULT_SETTINGS[key]).to_i
  end

  def normalize_settings
    self.settings = Scheduling::CalendarValidator.normalize(settings)
  end

  def timezone_must_be_valid
    return if timezone.blank?
    return if ActiveSupport::TimeZone[timezone].present?

    errors.add(:timezone, :invalid)
  end
end
