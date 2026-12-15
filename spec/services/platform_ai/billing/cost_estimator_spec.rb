# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::CostEstimator do
  around do |example|
    PlatformAi::Billing::Config.reset!
    with_modified_env(
      'PLATFORM_AI_MODEL' => 'gpt-4.1-nano',
      'PLATFORM_AI_INPUT_USD_PER_M' => '0.10',
      'PLATFORM_AI_OUTPUT_USD_PER_M' => '0.40',
      'PLATFORM_AI_PACK_PRICE_BRL' => '250',
      'PLATFORM_AI_PACK_CREDITS' => '10000'
    ) { example.run }
  ensure
    PlatformAi::Billing::Config.reset!
  end

  describe 'golden chat vectors' do
    let(:fx) { BigDecimal('6.20') }

    {
      [1_000_000, 0] => '24.8',
      [0, 1_000_000] => '99.2',
      [1000, 500] => '0.0744',
      [1, 1] => '0.0002',
      [1, 0] => '0.0001',
      [0, 0] => '0.0001',
      [10_000, 2000] => '0.4464',
      [2_500_000, 800_000] => '141.36',
      [333, 0] => '0.0083',
      [500_000, 250_000] => '37.2'
    }.each do |(prompt_tokens, completion_tokens), expected|
      it "debits #{expected} credits for #{prompt_tokens} in / #{completion_tokens} out" do
        quote = described_class.chat(
          model: 'gpt-4.1-nano',
          prompt_tokens: prompt_tokens,
          completion_tokens: completion_tokens,
          fx: fx
        )
        credits = PlatformAi::Billing::CreditDebit.from_brl(
          custo_brl: quote[:custo_brl],
          brl_per_credit: PlatformAi::Billing::Config.brl_per_credit
        )

        expect(credits).to eq(BigDecimal(expected))
      end
    end
  end

  describe '.chat' do
    it 'raises when the model has no price in env' do
      expect do
        described_class.chat(model: 'gpt-4o', prompt_tokens: 10, completion_tokens: 10, fx: BigDecimal('6.20'))
      end.to raise_error(PlatformAi::Billing::UnknownModelError)
    end
  end
end
