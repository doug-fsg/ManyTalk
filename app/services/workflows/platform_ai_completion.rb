# frozen_string_literal: true

module Workflows
  class PlatformAiCompletion
    TOKENS_PER_CREDIT = 1000

    def self.complete(account:, messages:, source: 'workflow')
      new(account: account, messages: messages, source: source).complete
    end

    pattr_initialize [:account!, :messages!, :source]

    def complete
      return { error: :quota_exceeded } unless PlatformAi::QuotaGuard.allow?(account: account)

      result = PlatformAi::ChatClient.complete(messages: messages)
      tokens = result[:total_tokens].to_i
      credits = tokens.to_d / TOKENS_PER_CREDIT
      PlatformAi::QuotaGuard.charge!(account: account, credits: credits, source: source, tokens: tokens)

      { content: result[:content], total_tokens: tokens, credits_charged: credits }
    rescue PlatformAi::ChatClient::RequestError => e
      { error: :llm_error, detail: e.message }
    end
  end
end
