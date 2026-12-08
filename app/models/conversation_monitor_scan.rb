# frozen_string_literal: true

# == Schema Information
#
# Table name: conversation_monitor_scans
#
#  id                      :bigint           not null, primary key
#  conversation_status     :string           default("resolved"), not null
#  credits_charged         :decimal(16, 4)   default(0.0), not null
#  eligible_count          :integer          default(0), not null
#  error_message           :string
#  estimated_credits       :decimal(16, 4)   default(0.0), not null
#  matched_count           :integer          default(0), not null
#  max_conversations       :integer          default(100), not null
#  processed_count         :integer          default(0), not null
#  since_at                :datetime
#  status                  :string           default("queued"), not null
#  until_at                :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  conversation_monitor_id :bigint           not null
#
# Indexes
#
#  index_conversation_monitor_scans_on_account_id  (account_id)
#  index_monitor_scans_on_monitor_id               (conversation_monitor_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (conversation_monitor_id => conversation_monitors.id) ON DELETE => cascade
#
class ConversationMonitorScan < ApplicationRecord
  STATUSES = %w[queued running completed failed].freeze
  CONVERSATION_STATUSES = %w[resolved open pending snoozed].freeze

  belongs_to :account
  belongs_to :conversation_monitor

  validates :status, inclusion: { in: STATUSES }
  validates :conversation_status, inclusion: { in: CONVERSATION_STATUSES }
  validates :max_conversations, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 500 }
end
