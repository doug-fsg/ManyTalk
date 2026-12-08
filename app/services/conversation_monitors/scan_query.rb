# frozen_string_literal: true

module ConversationMonitors
  class ScanQuery
    MAX_CONVERSATIONS = 500
    DEFAULT_LIMIT = 100
    CREDITS_PER_CONVERSATION = BigDecimal('0.05')
    STATUSES = ConversationMonitorScan::CONVERSATION_STATUSES

    def initialize(account:, monitor:, params:)
      @account = account
      @monitor = monitor
      @params = params
    end

    def estimate
      ids = conversation_ids
      {
        eligible_count: ids.size,
        estimated_credits: (ids.size * CREDITS_PER_CONVERSATION).round(4),
        remaining_credits: remaining_credits,
        conversation_status: conversation_status,
        max_conversations: max_conversations,
        since_at: since_at,
        until_at: until_at
      }
    end

    def conversation_ids
      scope.limit(max_conversations).pluck(:id)
    end

    def conversation_status
      status = @params[:conversation_status].to_s.presence || 'resolved'
      STATUSES.include?(status) ? status : 'resolved'
    end

    def max_conversations
      value = @params[:max_conversations].presence || @params[:limit].presence || DEFAULT_LIMIT
      [[value.to_i, 1].max, MAX_CONVERSATIONS].min
    end

    def since_at
      parse_time(@params[:since] || @params[:since_at])
    end

    def until_at
      parsed = parse_time(@params[:until] || @params[:until_at])
      return if parsed.blank?

      date_only?(@params[:until] || @params[:until_at]) ? parsed.end_of_day : parsed
    end

    private

    def scope
      relation = @account.conversations.where(status: conversation_status)
      relation = relation.where(last_activity_at: since_at..) if since_at
      relation = relation.where(last_activity_at: ..until_at) if until_at
      matched_ids = @monitor.evaluations.matched.select(:conversation_id)
      relation.where.not(id: matched_ids).order(last_activity_at: :desc)
    end

    def remaining_credits
      limit = @account.ai_credit_limit
      return if limit.nil?

      [limit.to_d - @account.ai_credits_used.to_d, 0].max
    end

    def parse_time(value)
      return value if value.respond_to?(:acts_like_time?) && value.acts_like_time?
      return if value.blank?

      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end

    def date_only?(value)
      value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
    end
  end
end
