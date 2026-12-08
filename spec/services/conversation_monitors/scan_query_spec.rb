# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::ScanQuery do
  let(:account) { create(:account, ai_credit_limit: 10, ai_credits_used: 1) }
  let(:monitor) { create(:conversation_monitor, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'counts resolved conversations and skips ones that already matched' do
    eligible = create(:conversation, account: account, inbox: inbox, status: :resolved, last_activity_at: 1.day.ago)
    create(:conversation, account: account, inbox: inbox, status: :open, last_activity_at: 1.day.ago)
    matched = create(:conversation, account: account, inbox: inbox, status: :resolved, last_activity_at: 1.day.ago)
    monitor.evaluations.create!(
      account: account,
      conversation: matched,
      status: 'matched',
      score: 0.9,
      matched_at: Time.current,
      evaluated_at: Time.current
    )

    query = described_class.new(
      account: account,
      monitor: monitor,
      params: { conversation_status: 'resolved', max_conversations: 100 }
    )

    expect(query.estimate[:eligible_count]).to eq(1)
    expect(query.conversation_ids).to eq([eligible.id])
    expect(query.estimate[:estimated_credits]).to eq(BigDecimal('0.05'))
  end
end
