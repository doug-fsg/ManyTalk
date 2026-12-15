# frozen_string_literal: true

module PlatformAi
  module Billing
    class UnitCostTable
      VERSION = 'env-v1'

      def self.price_for!(model_name)
        price = Config.price_for(model_name)
        return price if price

        raise_unknown!(model_name)
      end

      def self.transcribe_usd_per_minute!
        price = Config.transcribe_usd_per_minute
        return price if price

        raise_unknown!('transcribe')
      end

      def self.raise_unknown!(model_name)
        Rails.logger.error("platform_ai_unknown_model model=#{model_name}")
        raise UnknownModelError, "modelo sem preço: #{model_name}"
      end
      private_class_method :raise_unknown!
    end
  end
end
