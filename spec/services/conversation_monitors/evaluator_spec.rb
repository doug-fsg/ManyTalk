# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::Evaluator do
  let(:account) { create(:account, ai_credit_limit: 10, ai_credits_used: 0) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let!(:monitor) { create(:conversation_monitor, account: account) }

  before do
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: 'A entrega atrasou')
    allow(Rails.configuration.dispatcher).to receive(:dispatch)
  end

  it 'dispatches monitor_matched once when the score crosses the threshold' do
    allow(Workflows::PlatformAiCompletion).to receive(:complete).and_return(
      content: %({"scores":{"#{monitor.id}":0.91}}),
      total_tokens: 200,
      credits_charged: 0.2
    )

    result = described_class.call(account: account, conversation: conversation, monitors: [monitor], source: 'monitor')

    expect(result[:matched_ids]).to eq([monitor.id])
    expect(Rails.configuration.dispatcher).to have_received(:dispatch).with(
      Events::Types::MONITOR_MATCHED,
      kind_of(Time),
      hash_including(conversation: conversation, monitor: monitor)
    )
  end

  it 'does not dispatch when the score is below the threshold' do
    allow(Workflows::PlatformAiCompletion).to receive(:complete).and_return(
      content: %({"scores":{"#{monitor.id}":0.1}}),
      total_tokens: 50,
      credits_charged: 0.05
    )

    described_class.call(account: account, conversation: conversation, monitors: [monitor], source: 'monitor')

    expect(Rails.configuration.dispatcher).not_to have_received(:dispatch)
  end

  it 'does not dispatch again for a conversation that already matched' do
    monitor.evaluations.create!(
      account: account,
      conversation: conversation,
      status: 'matched',
      score: 0.9,
      matched_at: Time.current,
      evaluated_at: Time.current
    )

    expect(Workflows::PlatformAiCompletion).not_to receive(:complete)

    described_class.call(account: account, conversation: conversation, monitors: [monitor], source: 'monitor')

    expect(Rails.configuration.dispatcher).not_to have_received(:dispatch)
  end
end
