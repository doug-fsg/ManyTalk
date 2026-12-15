# frozen_string_literal: true

module PlatformAi
  module Billing
    # Alertas Sentry de baixo volume para billing v2 e atendimento_ia_nativo.
    # Não substitui logs estruturados; só torna incidentes acionáveis em staging/production.
    class SentryReporter
      FEATURE_TAG = 'atendimento_ia_nativo'
      DEDUPE_CACHE_PREFIX = 'platform_ai:sentry:dedupe:'

      class << self
        def report_message(message, level: :warning, account: nil, tags: {}, context: {})
          return unless sentry_enabled?

          Sentry.with_scope do |scope|
            apply_scope(scope, account: account, tags: tags, context: context)
            Sentry.capture_message(message.to_s, level: map_level(level))
          end
        end

        def report_exception(exception, account: nil, tags: {}, context: {})
          return unless sentry_enabled?

          Sentry.with_scope do |scope|
            apply_scope(scope, account: account, tags: tags, context: context)
            Sentry.capture_exception(exception)
          end
          Rails.logger.error(exception)
        end

        def report_enforce_block!(exception, account:, source:, model: nil)
          return unless sentry_enabled?
          return unless Rollout.enforce?

          report_exception(
            exception,
            account: account,
            tags: {
              platform_ai_billing: 'enforce_block',
              platform_ai_source: source.to_s,
              platform_ai_model: model.to_s.presence || 'unknown'
            },
            context: { feature: FEATURE_TAG, source: source.to_s, model: model }
          )
        end

        def report_once(cache_key, expires_in: 24.hours)
          return unless sentry_enabled?
          return if Rails.cache.read(dedupe_key(cache_key))

          Rails.cache.write(dedupe_key(cache_key), true, expires_in: expires_in)
          yield
        end

        private

        def sentry_enabled?
          ENV['SENTRY_DSN'].present?
        end

        def dedupe_key(key)
          "#{DEDUPE_CACHE_PREFIX}#{key}"
        end

        def apply_scope(scope, account:, tags:, context:)
          scope.set_tags({ platform_ai: FEATURE_TAG }.merge(tags.compact))
          scope.set_context('platform_ai_billing', context) if context.present?

          return if account.blank?

          scope.set_context('account', { id: account.id, name: account.name })
          scope.set_tags(account_id: account.id)
        end

        def map_level(level)
          case level.to_sym
          when :error, :fatal then :error
          when :info then :info
          else :warning
          end
        end
      end
    end
  end
end