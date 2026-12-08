# frozen_string_literal: true

class ConversationMonitorListener < BaseListener
  def message_created(event)
    message, = extract_message_and_account(event)
    return if message.blank?

    ConversationMonitors::Scheduler.enqueue(message)
  rescue StandardError => e
    Rails.logger.error("conversation_monitor_listener_failed error=#{e.class} message_id=#{message&.id}")
  end
end
