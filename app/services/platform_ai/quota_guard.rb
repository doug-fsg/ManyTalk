# frozen_string_literal: true

module PlatformAi
  class QuotaGuard
    def self.allow?(account:)
      limit = account.ai_credit_limit
      return true if limit.nil?

      account.ai_credits_used.to_d < limit.to_d
    end

    def self.charge!(account:, credits:, source: nil, tokens: 0)
      charged = credits.to_d
      account.increment!(:ai_credits_used, charged)
      record_event!(account: account, credits: charged, source: source, tokens: tokens) if charged.positive?
      PlatformAi::QuotaEnforcer.sync!(account: account)
    end

    def self.record_event!(account:, credits:, source:, tokens: 0)
      return if source.blank?

      PlatformAi::CreditEvent.create!(
        account: account,
        source: source.to_s,
        credits: credits,
        tokens: tokens.to_i
      )
    rescue StandardError => e
      Rails.logger.error("platform_ai_credit_event_failed error=#{e.class} source=#{source}")
    end
    private_class_method :record_event!
  end
end
