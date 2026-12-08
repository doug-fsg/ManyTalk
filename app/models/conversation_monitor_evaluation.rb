# frozen_string_literal: true

# == Schema Information
#
# Table name: conversation_monitor_evaluations
#
#  id                      :bigint           not null, primary key
#  evaluated_at            :datetime
#  matched_at              :datetime
#  score                   :float
#  status                  :string           default("pending"), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  conversation_id         :integer          not null
#  conversation_monitor_id :bigint           not null
#
# Indexes
#
#  index_conversation_monitor_evaluations_on_account_id       (account_id)
#  index_conversation_monitor_evaluations_on_conversation_id  (conversation_id)
#  index_monitor_evaluations_on_monitor_and_conversation      (conversation_monitor_id,conversation_id) UNIQUE
#  index_monitor_evaluations_on_monitor_and_status            (conversation_monitor_id,status)
#  index_monitor_evaluations_on_monitor_id                    (conversation_monitor_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (conversation_id => conversations.id) ON DELETE => cascade
#  fk_rails_...  (conversation_monitor_id => conversation_monitors.id) ON DELETE => cascade
#
class ConversationMonitorEvaluation < ApplicationRecord
  STATUSES = %w[pending matched unmatched error].freeze

  belongs_to :account
  belongs_to :conversation_monitor
  belongs_to :conversation

  validates :status, inclusion: { in: STATUSES }

  scope :matched, -> { where(status: 'matched') }
end
