# frozen_string_literal: true

module ConversationMonitors
  class Usage
    def initialize(account_id)
      @account_id = account_id
    end

    def snapshot
      account = Account.find(@account_id)
      active_count = account.conversation_monitors.active.count
      max = ConversationMonitor::MAX_PER_ACCOUNT
      {
        active_count: active_count,
        max_monitors: max,
        limit_reached: active_count >= max
      }
    end
  end
end