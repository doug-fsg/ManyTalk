# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::SendInteractiveMessage do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account) }
  let(:items) { [{ title: 'Reservar', value: 'sched:menu:book' }] }

  context 'with WhatsApp Cloud (Meta)' do
    let(:whatsapp_channel) do
      create(:channel_whatsapp, account: account, provider: 'whatsapp_cloud', validate_provider_config: false, sync_templates: false)
    end
    let(:inbox) { create(:inbox, account: account, channel: whatsapp_channel) }
    let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }

    it 'sends a numbered text menu instead of interactive buttons' do
      described_class.new(
        conversation: conversation,
        content: 'Escolha',
        items: items
      ).perform

      message = conversation.messages.outgoing.last
      expect(message.content_type).to eq('text')
      expect(message.content).to include('1️⃣ Reservar')
      expect(message.content_attributes['items']).to be_present
      expect(message.content_attributes['scheduling_text_menu']).to eq(true)
    end
  end

  context 'with WhatsApp Web (API inbox)' do
    let(:api_channel) do
      create(:channel_api, account: account, additional_attributes: { 'source' => 'whatsapp_web' })
    end
    let(:inbox) { create(:inbox, account: account, channel: api_channel) }
    let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }

    it 'sends plain text with emoji numbers' do
      described_class.new(
        conversation: conversation,
        content: 'O que você quer fazer?',
        items: items,
        menu_footer: 'Digite 1'
      ).perform

      message = conversation.messages.outgoing.last
      expect(message.content_type).to eq('text')
      expect(message.content).to include('1️⃣')
      expect(message.content).to include('Digite 1')
      expect(message.content_attributes['scheduling_text_menu']).to eq(true)
    end
  end
end
