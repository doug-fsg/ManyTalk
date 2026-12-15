# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::Reconciliation do
  let(:account) { create(:account, ai_credit_limit: 10_000, ai_credits_used: 0) }

  around do |example|
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    PlatformAi::Billing::Config.reset!
    with_modified_env(
      'PLATFORM_AI_PACK_PRICE_BRL' => '250',
      'PLATFORM_AI_PACK_CREDITS' => '10000',
      'PLATFORM_AI_OPENAI_REPORTED_BRL' => nil
    ) { example.run }
  ensure
    Rails.cache = original_cache
    PlatformAi::Billing::Config.reset!
  end

  it 'halts v2 billing when the reported OpenAI cost exceeds the estimate' do
    PlatformAi::CreditEvent.create!(account: account, source: 'attendant', credits: 1, tokens: 10)

    with_modified_env('PLATFORM_AI_OPENAI_REPORTED_BRL' => '10') do
      PlatformAi::Billing::Config.reset!
      report = described_class.call
      expect(report[:alert]).to eq('over_reported')
    end

    expect(PlatformAi::Billing::Rollout.halted?).to be(true)
  end

  it 'records the estimate when no OpenAI figure was provided' do
    report = described_class.call

    expect(report[:alert]).to be_nil
    expect(PlatformAi::Billing::Rollout.halted?).to be(false)
  end
end
