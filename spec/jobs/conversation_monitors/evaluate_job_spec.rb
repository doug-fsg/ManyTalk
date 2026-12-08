# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::EvaluateJob do
  let(:account) { create(:account, ai_credit_limit: 10, ai_credits_used: 0) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let!(:monitor) { create(:conversation_monitor, account: account) }

  before do
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: 'A entrega atrasou')
    allow(Redis::Alfred).to receive(:delete)
  end

  it 'stores a match and charges credits through the shared AI completion' do
    expect(Workflows::PlatformAiCompletion).to receive(:complete).and_return(
      content: %({"scores":{"#{monitor.id}":0.91}}),
      total_tokens: 200,
      credits_charged: 0.2
    )

    described_class.perform_now(account.id, conversation.id)

    evaluation = monitor.evaluations.find_by(conversation_id: conversation.id)
    expect(evaluation.status).to eq('matched')
    expect(evaluation.score).to be_within(0.001).of(0.91)
  end

  it 'does not call the model when credits are exhausted' do
    account.update!(ai_credits_used: 10)
    expect(Workflows::PlatformAiCompletion).not_to receive(:complete)

    described_class.perform_now(account.id, conversation.id)
  end

  it 'does not re-score a conversation that already matched' do
    monitor.evaluations.create!(
      account: account,
      conversation: conversation,
      status: 'matched',
      score: 0.9,
      matched_at: Time.current,
      evaluated_at: Time.current
    )
    expect(Workflows::PlatformAiCompletion).not_to receive(:complete)

    described_class.perform_now(account.id, conversation.id)
  end
end
