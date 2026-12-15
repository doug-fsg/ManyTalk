# frozen_string_literal: true

module PlatformAi
  module Billing
    class UsageCharge
      LEGACY_TOKENS_PER_CREDIT = 1000

      def self.charge!(account:, source:, tokens:, model: nil, prompt_tokens: 0, completion_tokens: 0, audio_seconds: nil, sandbox: false)
        tokens = tokens.to_i
        return { credits: BigDecimal('0'), tokens: tokens } if sandbox

        legacy = legacy_credits(tokens: tokens, audio_seconds: audio_seconds)
        unless Rollout.shadow? || Rollout.enforce?
          debit!(account, legacy, source, tokens)
          return { credits: legacy, tokens: tokens }
        end

        quote = quote_for(
          model: model,
          prompt_tokens: prompt_tokens,
          completion_tokens: completion_tokens,
          audio_seconds: audio_seconds
        )
        if quote.nil?
          debit!(account, legacy, source, tokens)
          return { credits: legacy, tokens: tokens }
        end

        log_quote(account: account, source: source, tokens: tokens, quote: quote, legacy: legacy)
        credits = Rollout.enforce? ? quote[:credits] : legacy
        debit!(account, credits, source, tokens)
        { credits: credits, tokens: tokens, shadow_credits: quote[:credits] }
      rescue UnknownModelError => e
        SentryReporter.report_enforce_block!(e, account: account, source: source, model: model)
        raise
      end

      def self.legacy_credits(tokens:, audio_seconds:)
        return tokens.to_d / LEGACY_TOKENS_PER_CREDIT if audio_seconds.nil?

        seconds = audio_seconds.to_d
        seconds = BigDecimal('6') if seconds <= 0
        per_minute = AiAttendant::AudioTranscriber::CREDITS_PER_MINUTE
        [(per_minute * seconds / 60).round(4), BigDecimal('0.01')].max
      end
      private_class_method :legacy_credits

      def self.quote_for(model:, prompt_tokens:, completion_tokens:, audio_seconds:)
        if audio_seconds.nil?
          UnitCostTable.price_for!(model)
        else
          UnitCostTable.transcribe_usd_per_minute!
        end

        brl_per_credit = Config.brl_per_credit
        raise UnknownModelError, 'pacote ausente' if brl_per_credit.nil?

        fx = ExchangeRate.usd_brl
        raise UnknownModelError, 'câmbio ausente' if fx.nil?

        estimate = if audio_seconds.nil?
                     CostEstimator.chat(
                       model: model,
                       prompt_tokens: prompt_tokens,
                       completion_tokens: completion_tokens,
                       fx: fx
                     )
                   else
                     CostEstimator.audio(seconds: audio_seconds, fx: fx)
                   end
        estimate.merge(credits: CreditDebit.from_brl(custo_brl: estimate[:custo_brl], brl_per_credit: brl_per_credit))
      rescue UnknownModelError => e
        Rails.logger.error("platform_ai_billing_unpriced model=#{model} error=#{e.message}")
        raise if Rollout.enforce?

        nil
      end
      private_class_method :quote_for

      def self.log_quote(account:, source:, tokens:, quote:, legacy:)
        Rails.logger.info(
          {
            event: Rollout.enforce? ? 'platform_ai_billing_v2' : 'platform_ai_billing_shadow',
            account_id: account.id,
            source: source,
            tokens: tokens,
            model: quote[:model],
            prompt_tokens: quote[:prompt_tokens],
            completion_tokens: quote[:completion_tokens],
            custo_brl_estimado: quote[:custo_brl].to_s('F'),
            fx_usado: quote[:fx].to_s('F'),
            tabela_versao: quote[:tabela_versao],
            creditos: quote[:credits].to_s('F'),
            creditos_legado: legacy.to_s('F')
          }.to_json
        )
      end
      private_class_method :log_quote

      def self.debit!(account, credits, source, tokens)
        QuotaGuard.charge!(account: account, credits: credits, source: source, tokens: tokens)
      end
      private_class_method :debit!
    end
  end
end
