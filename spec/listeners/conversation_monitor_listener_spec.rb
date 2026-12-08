# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitorListener do
  let(:listener) { described_class.instance }
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:message) do
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: 'atrasou')
  end
  let(:event) { Events::Base.new('message.created', Time.zone.now, message: message) }

  before do
    create(:conversation_monitor, account: account)
    allow(Redis::Alfred).to receive(:set).and_return(true)
  end

  it 'does not enqueue when the feature is off' do
    expect { listener.message_created(event) }.not_to have_enqueued_job(ConversationMonitors::EvaluateJob)
  end

  it 'enqueues an evaluation when both features are on' do
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')

    expect { listener.message_created(event) }
      .to have_enqueued_job(ConversationMonitors::EvaluateJob)
      .with(account.id, conversation.id)
  end

  it 'ignores private notes' do
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
    message.update!(private: true)

    expect { listener.message_created(event) }.not_to have_enqueued_job(ConversationMonitors::EvaluateJob)
  end
end
