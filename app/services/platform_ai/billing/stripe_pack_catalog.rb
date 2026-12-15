# frozen_string_literal: true

module PlatformAi
  module Billing
    class StripePackCatalog
      ENV_KEY = 'PLATFORM_AI_STRIPE_PACKS'

      def self.for_price(price_id)
        return if price_id.blank?

        raw = ENV.fetch(ENV_KEY, nil)
        return if raw.blank?

        entry = JSON.parse(raw)[price_id.to_s]
        return if entry.blank?

        credits = BigDecimal(entry.fetch('credits').to_s)
        price_brl = BigDecimal(entry.fetch('price_brl').to_s)
        { credits: credits, price_brl: price_brl }
      rescue JSON::ParserError, KeyError, ArgumentError => e
        Rails.logger.error("platform_ai_stripe_pack_invalid error=#{e.class}")
        nil
      end
    end
  end
end
