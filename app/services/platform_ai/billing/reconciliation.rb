# frozen_string_literal: true

module PlatformAi
  module Billing
    class Reconciliation
      TOLERANCE = BigDecimal('1.03')

      def self.call(period: Time.current.all_day, reported_brl: reported_cost)
        brl_per_credit = Config.brl_per_credit
        return if brl_per_credit.nil?

        credits = PlatformAi::CreditEvent.where(created_at: period).sum(:credits).to_d
        estimated = credits * brl_per_credit
        report = {
          credits: credits.to_s('F'),
          estimated_brl: estimated.to_s('F'),
          reported_brl: reported_brl&.to_s('F'),
          reference_budget_brl: reference_budget.to_s('F')
        }

        if over_reported?(estimated, reported_brl)
          report[:alert] = 'over_reported'
          Rails.logger.error("platform_ai_reconciliation_critical #{report.to_json}")
          SentryReporter.report_message(
            'platform_ai_reconciliation_critical',
            level: :error,
            tags: { platform_ai_billing: 'reconciliation', alert: 'over_reported' },
            context: report
          )
          Rollout.halt!(reason: 'reconciliation', context: report)
        elsif estimated > reference_budget && reference_budget.positive?
          report[:alert] = 'over_budget'
          Rails.logger.error("platform_ai_margin_warning #{report.to_json}")
          SentryReporter.report_message(
            'platform_ai_margin_warning',
            level: :warning,
            tags: { platform_ai_billing: 'reconciliation', alert: 'over_budget' },
            context: report
          )
        else
          Rails.logger.info("platform_ai_reconciliation #{report.to_json}")
        end

        report
      end

      def self.reported_cost
        raw = ENV.fetch('PLATFORM_AI_OPENAI_REPORTED_BRL', nil)
        return if raw.blank?

        BigDecimal(raw)
      rescue ArgumentError
        nil
      end

      def self.reference_budget
        price = Config.pack_price_brl
        return BigDecimal('0') if price.nil?

        Account.where.not(ai_credit_limit: nil).count * price
      end

      def self.over_reported?(estimated, reported_brl)
        return false if reported_brl.nil?
        return true if estimated.zero? && reported_brl.positive?

        (reported_brl / estimated) > TOLERANCE
      end
      private_class_method :reported_cost, :reference_budget, :over_reported?
    end
  end
end
