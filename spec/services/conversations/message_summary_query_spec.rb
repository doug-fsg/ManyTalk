require 'rails_helper'

RSpec.describe Conversations::MessageSummaryQuery do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'returns the same ids and unread count MessageSummary would load per conversation' do
    seen = create(:conversation, account: account, inbox: inbox, agent_last_seen_at: 1.hour.ago)
    unseen = create(:conversation, account: account, inbox: inbox, agent_last_seen_at: nil)
    create(:message, account: account, inbox: inbox, conversation: seen, message_type: :incoming, created_at: 2.hours.ago)
    create(:message, account: account, inbox: inbox, conversation: seen, message_type: :outgoing, created_at: 1.minute.ago)
    create(:message, account: account, inbox: inbox, conversation: unseen, message_type: :incoming)
    create(:message, account: account, inbox: inbox, conversation: unseen, message_type: :activity)

    rows = described_class.new([seen.id, unseen.id]).rows.index_by(&:conversation_id)

    [seen, unseen].each do |conversation|
      summary = Conversations::MessageSummary.new(conversation)
      row = rows[conversation.id]

      expect(row.last_message_id).to eq(summary.last_message&.id)
      expect(row.last_non_activity_message_id).to eq(summary.last_non_activity_message&.id)
      expect(row.unread_count).to eq(summary.unread_count)
    end
  end
end
