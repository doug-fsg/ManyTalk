# frozen_string_literal: true

module PlatformAi
  module Billing
    class Renewal
      DEFAULT_CREDITS = BigDecimal('10000')

      def self.default_credits
        Config.pack_credits || DEFAULT_CREDITS
      end

      def self.reset_usage!(account)
        account.update!(ai_credits_used: 0)
        UsageCache.expire!(account)
        QuotaEnforcer.sync!(account: account)
      end

      def self.apply_pack!(account, credits:)
        account.update!(ai_credit_limit: credits, ai_credits_used: 0)
        UsageCache.expire!(account)
        QuotaEnforcer.sync!(account: account)
      end
    end
  end
end
