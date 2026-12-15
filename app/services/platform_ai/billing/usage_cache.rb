# frozen_string_literal: true

module PlatformAi
  module Billing
    class UsageCache
      TTL = 45.seconds

      def self.fetch(account)
        Rails.cache.fetch(key(account), expires_in: TTL) { yield }
      end

      def self.expire!(account)
        Rails.cache.delete(key(account))
      end

      def self.key(account)
        "ai_usage:#{account.id}"
      end
    end
  end
end
