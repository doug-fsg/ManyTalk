# frozen_string_literal: true

module PlatformAi
  module Billing
    class Rollout
      HALT_KEY = 'platform_ai:billing:v2:halt'

      def self.shadow?
        Config.shadow?
      end

      def self.enforce?
        Config.enforce? && !halted?
      end

      def self.halt!(reason:, context: {})
        reason = reason.to_s
        Rails.cache.write(HALT_KEY, reason, expires_in: 7.days)
        Rails.logger.error("platform_ai_billing_halt reason=#{reason}")
        return if context[:alert] == 'over_reported'

        SentryReporter.report_message(
          "platform_ai_billing_halt reason=#{reason}",
          level: :error,
          tags: { platform_ai_billing: 'halt', halt_reason: reason },
          context: context.presence || { reason: reason }
        )
      end

      def self.halted?
        Rails.cache.read(HALT_KEY).present?
      end
    end
  end
end
