# What a conversation payload shows from the conversation's messages.
# Used when a single conversation is rendered (show, update) and as the
# reference implementation the list loader must match.
class Conversations::MessageSummary
  def initialize(conversation)
    @conversation = conversation
  end

  # Newest message of any type. Tie on created_at goes to the higher id so the
  # dashboard seed (messages[0]) stays stable when activity and survey share a timestamp.
  def last_message
    messages.includes([{ attachments: [{ file_attachment: [:blob] }] }])
            .reorder(created_at: :desc, id: :desc)
            .first
  end

  # Same order as Message.non_activity_messages (id desc).
  def last_non_activity_message
    messages.non_activity_messages.first
  end

  def unread_count
    @conversation.unread_incoming_messages.count
  end

  private

  def messages
    @conversation.messages.where(account_id: @conversation.account_id)
  end
end
