# frozen_string_literal: true

# == Schema Information
#
# Table name: platform_ai_credit_events
#
#  id         :bigint           not null, primary key
#  credits    :decimal(16, 4)   not null
#  source     :string           not null
#  tokens     :integer          default(0), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint           not null
#
# Indexes
#
#  index_platform_ai_credit_events_on_account_and_source  (account_id,source)
#  index_platform_ai_credit_events_on_account_id          (account_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#
module PlatformAi
  class CreditEvent < ApplicationRecord
    self.table_name = 'platform_ai_credit_events'

    SOURCES = %w[attendant monitor workflow].freeze

    belongs_to :account

    validates :source, inclusion: { in: SOURCES }
    validates :credits, numericality: { greater_than_or_equal_to: 0 }
  end
end
