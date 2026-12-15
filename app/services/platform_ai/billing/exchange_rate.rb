# frozen_string_literal: true

module PlatformAi
  module Billing
    class ExchangeRate
      CACHE_KEY = 'platform_ai:billing:usd_brl:v1'
      LOCK_KEY = 'platform_ai:billing:usd_brl:lock'
      LOCK_TTL = 20.seconds
      WAIT_ATTEMPTS = 10
      WAIT_INTERVAL = 0.05

      def self.usd_brl
        new.usd_brl
      end

      def usd_brl
        cached = read_cache
        return value_for(cached) if cached

        refresh
      end

      private

      def refresh
        return wait_or_fallback unless acquire_lock

        begin
          rate = BcbQuote.fetch
          if rate
            write_cache('source' => 'bcb', 'rate' => rate.to_s('F'), 'fetched_at' => Time.current.iso8601)
            rate
          else
            remember_fallback
          end
        ensure
          Rails.cache.delete(LOCK_KEY)
        end
      end

      def remember_fallback
        write_cache('source' => 'fallback', 'fetched_at' => Time.current.iso8601)
        rate = Config.usd_brl_fallback
        Rails.logger.warn("platform_ai_usd_brl_fallback rate=#{rate}")
        SentryReporter.report_once('usd_brl_fallback') do
          SentryReporter.report_message(
            "platform_ai_usd_brl_fallback rate=#{rate}",
            level: :warning,
            tags: { platform_ai_billing: 'fx_fallback' },
            context: { rate: rate.to_s('F') }
          )
        end
        rate
      end

      def wait_or_fallback
        WAIT_ATTEMPTS.times do
          sleep WAIT_INTERVAL
          cached = read_cache
          return value_for(cached) if cached
        end
        Config.usd_brl_fallback
      end

      def value_for(cached)
        return Config.usd_brl_fallback if cached['source'] == 'fallback'
        return if cached['rate'].blank?

        BigDecimal(cached['rate'])
      end

      def acquire_lock
        Rails.cache.write(LOCK_KEY, true, unless_exist: true, expires_in: LOCK_TTL)
      end

      def read_cache
        Rails.cache.read(CACHE_KEY)
      end

      def write_cache(payload)
        Rails.cache.write(CACHE_KEY, payload, expires_in: Config.usd_brl_refresh_hours.hours)
      end
    end
  end
end
