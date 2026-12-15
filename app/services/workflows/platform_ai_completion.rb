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
      credits = PlatformAi::Billing::UsageCharge.charge!(
        account: account,
        source: source,
        tokens: tokens,
        model: result[:model],
        prompt_tokens: result[:prompt_tokens],
        completion_tokens: result[:completion_tokens]
      )[:credits]

      { content: result[:content], total_tokens: tokens, credits_charged: credits }
    rescue PlatformAi::Billing::UnknownModelError => e
      PlatformAi::Billing::SentryReporter.report_enforce_block!(
        e,
        account: account,
        source: source,
        model: PlatformAi::Billing::Config.model
      )
      raise
    rescue PlatformAi::ChatClient::RequestError => e
      { error: :llm_error, detail: e.message }
    end
  end
end
