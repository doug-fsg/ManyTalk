# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::TextMenuReply do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }
  let(:node_id) { 'sched_1' }

  before do
    create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :outgoing,
      content: "Menu\n1️⃣ Reservar",
      content_attributes: {
        scheduling_text_menu: true,
        workflow_node_id: node_id,
        items: [{ title: 'Reservar', value: 'sched:menu:book' }]
      }
    )
  end

  it 'maps a plain digit reply to the menu value' do
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: '1'
    )

    expect(
      described_class.resolve(conversation: conversation, message: message, node_id: node_id)
    ).to eq('sched:menu:book')
  end

  it 'maps a digit reply when the menu only stored scheduling items' do
    conversation.messages.outgoing.last.update!(
      content_attributes: {
        items: [{ title: 'Reservar', value: 'sched:menu:book' }]
      }
    )
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: '1'
    )

    expect(
      described_class.resolve(conversation: conversation, message: message, node_id: node_id)
    ).to eq('sched:menu:book')
  end
end
