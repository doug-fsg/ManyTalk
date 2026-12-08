# frozen_string_literal: true

class ConversationMonitors::EvaluateJob < ApplicationJob
  queue_as :low

  def perform(account_id, conversation_id)
    clear_debounce(conversation_id)
    account = Account.find_by(id: account_id)
    conversation = Conversation.find_by(id: conversation_id, account_id: account_id)
    return if account.blank? || conversation.blank?
    return unless ConversationMonitors::Availability.enabled?(account)

    ConversationMonitors::Evaluator.call(
      account: account,
      conversation: conversation,
      monitors: account.conversation_monitors.active.to_a,
      source: 'monitor'
    )
  end

  private

  def clear_debounce(conversation_id)
    Redis::Alfred.delete(format(Redis::Alfred::CONVERSATION_MONITOR_DEBOUNCE, conversation_id: conversation_id))
  rescue StandardError
    nil
  end
end
