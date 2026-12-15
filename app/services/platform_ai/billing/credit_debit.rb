# frozen_string_literal: true

module PlatformAi
  module Billing
    class CreditDebit
      SCALE = 4
      MINIMUM = BigDecimal('0.0001')

      def self.from_brl(custo_brl:, brl_per_credit:)
        raise ArgumentError, 'brl_per_credit' if brl_per_credit.nil? || brl_per_credit.to_d.zero?

        rounded = ceil_scale(custo_brl.to_d / brl_per_credit.to_d, SCALE)
        rounded.positive? ? rounded : MINIMUM
      end

      def self.ceil_scale(value, scale)
        factor = BigDecimal(10**scale)
        ceiled = (value * factor).ceil
        BigDecimal(ceiled.to_s) / factor
      end
      private_class_method :ceil_scale
    end
  end
end
