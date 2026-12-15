# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::ScanJob do
  let(:account) { create(:account, ai_credit_limit: 100, ai_credits_used: 0) }
  let(:monitor) { create(:conversation_monitor, account: account) }
  let(:scan) { ConversationMonitorScan.create!(account: account, conversation_monitor: monitor) }
  let(:conversation_ids) { (1..12).to_a }

  before do
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
    query = instance_double(ConversationMonitors::ScanQuery, conversation_ids: conversation_ids)
    allow(ConversationMonitors::ScanQuery).to receive(:new).and_return(query)
  end

  describe '#perform' do
    it 'reloads the account on a quota cadence instead of once per conversation' do
      reloads = 0
      allow_any_instance_of(Account).to receive(:reload).and_wrap_original do |method, *args|
        reloads += 1
        method.call(*args)
      end
      allow(Conversation).to receive(:find_by).and_return(nil)

      described_class.perform_now(scan.id)

      expect(reloads).to eq(2)
      expect(scan.reload).to have_attributes(status: 'completed', processed_count: 0)
    end

    it 'stops the scan before evaluating when the account has no credits left' do
      account.update!(ai_credits_used: 100)
      expect(ConversationMonitors::Evaluator).not_to receive(:call)

      described_class.perform_now(scan.id)

      expect(scan.reload).to have_attributes(status: 'completed', processed_count: 0)
    end
  end
end
