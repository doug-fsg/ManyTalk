# frozen_string_literal: true

module PlatformAi
  class QuotaGuard
    def self.allow?(account:)
      limit = account.ai_credit_limit
      return true if limit.nil?

      account.ai_credits_used.to_d < limit.to_d
    end

    def self.charge!(account:, credits:, source: nil, tokens: 0, force: false)
      charged = credits.to_d
      account.reload
      used_before = account.ai_credits_used.to_d
      account.increment!(:ai_credits_used, charged)
      used_after = account.ai_credits_used.to_d
      record_event!(account: account, credits: charged, source: source, tokens: tokens) if charged.positive?
      return unless sync_after_charge?(account: account, used_before: used_before, used_after: used_after, force: force)

      PlatformAi::QuotaEnforcer.sync!(account: account)
    end

    def self.sync_after_charge?(account:, used_before:, used_after:, force:)
      return true if force

      limit = account.ai_credit_limit
      return false if limit.nil?

      limit = limit.to_d
      used_before < limit && used_after >= limit
    end
    private_class_method :sync_after_charge?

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
      PlatformAi::Billing::SentryReporter.report_exception(
        e,
        account: account,
        tags: { platform_ai_billing: 'credit_event_failed', platform_ai_source: source.to_s },
        context: { credits: credits.to_s('F'), tokens: tokens.to_i }
      )
    end
    private_class_method :record_event!
  end
end
