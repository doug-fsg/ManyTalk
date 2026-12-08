# frozen_string_literal: true

# == Schema Information
#
# Table name: conversation_monitors
#
#  id          :bigint           not null, primary key
#  condition   :text             not null
#  icon        :string
#  icon_color  :string
#  name        :string           not null
#  paused_at   :datetime
#  source_type :string           default("monitor")
#  threshold   :float            default(0.6), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  user_id     :bigint
#
# Indexes
#
#  index_conversation_monitors_on_account_id   (account_id)
#  index_conversation_monitors_on_source_type  (source_type)
#  index_conversation_monitors_on_user_id      (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => nullify
#
class ConversationMonitor < ApplicationRecord
  MAX_PER_ACCOUNT = 20
  DEFAULT_THRESHOLD = 0.6
  MAX_CONDITION_LENGTH = 500

  belongs_to :account
  belongs_to :user, optional: true
  has_many :evaluations,
           class_name: 'ConversationMonitorEvaluation',
           dependent: :delete_all
  has_many :scans,
           class_name: 'ConversationMonitorScan',
           dependent: :delete_all

  validates :name, presence: true, length: { maximum: 100 }
  validates :condition, presence: true, length: { maximum: MAX_CONDITION_LENGTH }
  validates :threshold, numericality: { greater_than: 0, less_than_or_equal_to: 1 }

  scope :active, -> { where(paused_at: nil) }

  def active?
    paused_at.nil?
  end

  def pause!
    update!(paused_at: Time.current)
  end

  def resume!
    update!(paused_at: nil)
  end
end
