# frozen_string_literal: true

module PlatformAi
  module Billing
    class CostEstimator
      TOKENS_PER_MILLION = BigDecimal('1000000')
      SECONDS_PER_MINUTE = BigDecimal('60')
      AUDIO_MINIMUM_SECONDS = BigDecimal('6')

      def self.chat(model:, prompt_tokens:, completion_tokens:, fx:)
        price = UnitCostTable.price_for!(model)
        prompt = prompt_tokens.to_d
        completion = completion_tokens.to_d
        custo_usd = ((prompt / TOKENS_PER_MILLION) * price[:input_usd_per_m]) +
                    ((completion / TOKENS_PER_MILLION) * price[:output_usd_per_m])
        quote(model: model, prompt_tokens: prompt.to_i, completion_tokens: completion.to_i, custo_usd: custo_usd, fx: fx)
      end

      def self.audio(seconds:, fx:)
        usd_per_minute = UnitCostTable.transcribe_usd_per_minute!
        duration = seconds.to_d
        duration = AUDIO_MINIMUM_SECONDS if duration <= 0
        custo_usd = (duration / SECONDS_PER_MINUTE) * usd_per_minute
        quote(model: 'transcribe', prompt_tokens: 0, completion_tokens: 0, custo_usd: custo_usd, fx: fx)
          .merge(audio_seconds: duration)
      end

      def self.quote(model:, prompt_tokens:, completion_tokens:, custo_usd:, fx:)
        rate = fx.to_d
        {
          model: model,
          prompt_tokens: prompt_tokens,
          completion_tokens: completion_tokens,
          custo_usd: custo_usd,
          custo_brl: custo_usd * rate,
          fx: rate,
          tabela_versao: UnitCostTable::VERSION
        }
      end
      private_class_method :quote
    end
  end
end
