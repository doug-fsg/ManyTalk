# frozen_string_literal: true

module ConversationMonitors
  class Scheduler
    DEBOUNCE_SECONDS = 8

    def self.enqueue(message)
      new(message).enqueue
    end

    def initialize(message)
      @message = message
    end

    def enqueue
      return unless eligible?

      claimed = Redis::Alfred.set(debounce_key, @message.id, nx: true, ex: DEBOUNCE_SECONDS + 30)
      return unless claimed

      ConversationMonitors::EvaluateJob
        .set(wait: DEBOUNCE_SECONDS.seconds)
        .perform_later(@message.account_id, @message.conversation_id)
    rescue StandardError => e
      Rails.logger.error("conversation_monitor_enqueue_failed error=#{e.class} message_id=#{@message&.id}")
    end

    private

    def eligible?
      return false unless @message&.incoming? && !@message.private?
      return false unless ConversationMonitors::Availability.enabled?(@message.account)
      return false unless @message.account.conversation_monitors.active.exists?
      return false unless PlatformAi::QuotaGuard.allow?(account: @message.account)

      true
    end

    def debounce_key
      format(Redis::Alfred::CONVERSATION_MONITOR_DEBOUNCE, conversation_id: @message.conversation_id)
    end
  end
end
