# frozen_string_literal: true

module PlatformAi
  module Billing
    class Config
      DEFAULT_REFRESH_HOURS = 24

      class << self
        def model
          presence('PLATFORM_AI_MODEL')
        end

        def input_usd_per_m
          decimal('PLATFORM_AI_INPUT_USD_PER_M')
        end

        def output_usd_per_m
          decimal('PLATFORM_AI_OUTPUT_USD_PER_M')
        end

        def pack_price_brl
          decimal('PLATFORM_AI_PACK_PRICE_BRL')
        end

        def pack_credits
          decimal('PLATFORM_AI_PACK_CREDITS')
        end

        def brl_per_credit
          price = pack_price_brl
          credits = pack_credits
          return if price.nil? || credits.nil? || credits.zero?

          price / credits
        end

        def usd_brl_fallback
          decimal('PLATFORM_AI_USD_BRL')
        end

        def usd_brl_refresh_hours
          hours = integer('PLATFORM_AI_USD_BRL_REFRESH_HOURS')
          hours.nil? || hours <= 0 ? DEFAULT_REFRESH_HOURS : hours
        end

        def transcribe_usd_per_minute
          decimal('PLATFORM_AI_TRANSCRIBE_USD_PER_MINUTE')
        end

        def shadow?
          ActiveModel::Type::Boolean.new.cast(fetch('PLATFORM_AI_BILLING_V2_SHADOW'))
        end

        def enforce?
          raw = fetch('PLATFORM_AI_BILLING_V2_ENFORCE')
          return true if raw.blank?

          ActiveModel::Type::Boolean.new.cast(raw)
        end

        def price_for(model_name)
          return if model.blank? || !priced_model?(model_name)

          input = input_usd_per_m
          output = output_usd_per_m
          return if input.nil? || output.nil?

          { input_usd_per_m: input, output_usd_per_m: output }
        end

        def priced_model?(model_name)
          name = model_name.to_s
          return false if name.blank?

          name == model || name.start_with?("#{model}-")
        end

        def reset!
          @memo = nil
          @pid = nil
        end

        private

        def presence(key)
          fetch(key).presence
        end

        def fetch(key)
          store[key] = ENV.fetch(key, nil) unless store.key?(key)
          store[key]
        end

        def store
          if @pid != Process.pid
            @pid = Process.pid
            @memo = {}
          end
          @memo
        end

        def decimal(key)
          raw = fetch(key)
          return if raw.blank?

          BigDecimal(raw)
        rescue ArgumentError
          nil
        end

        def integer(key)
          raw = fetch(key)
          return if raw.blank?

          Integer(raw)
        rescue ArgumentError
          nil
        end
      end
    end
  end
end
