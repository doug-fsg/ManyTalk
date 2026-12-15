# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::UsageCharge do
  let(:account) { create(:account, ai_credit_limit: 100, ai_credits_used: 0) }

  around do |example|
    PlatformAi::Billing::Config.reset!
    example.run
  ensure
    PlatformAi::Billing::Config.reset!
  end

  def charge_chat
    described_class.charge!(
      account: account,
      source: 'workflow',
      tokens: 1000,
      model: 'gpt-4.1-nano',
      prompt_tokens: 1_000_000,
      completion_tokens: 0
    )
  end

  describe '.charge!' do
    it 'keeps tokens/1000 when shadow and enforce are off' do
      expect(PlatformAi::Billing::ExchangeRate).not_to receive(:usd_brl)

      result = charge_chat

      expect(result[:credits]).to eq(BigDecimal('1'))
      expect(account.reload.ai_credits_used).to eq(BigDecimal('1'))
    end

    it 'logs the new debit and still charges tokens/1000 in shadow mode' do
      with_modified_env(
        'PLATFORM_AI_BILLING_V2_SHADOW' => 'true',
        'PLATFORM_AI_BILLING_V2_ENFORCE' => 'false',
        'PLATFORM_AI_MODEL' => 'gpt-4.1-nano',
        'PLATFORM_AI_INPUT_USD_PER_M' => '0.10',
        'PLATFORM_AI_OUTPUT_USD_PER_M' => '0.40',
        'PLATFORM_AI_PACK_PRICE_BRL' => '250',
        'PLATFORM_AI_PACK_CREDITS' => '10000'
      ) do
        PlatformAi::Billing::Config.reset!
        allow(PlatformAi::Billing::ExchangeRate).to receive(:usd_brl).and_return(BigDecimal('6.20'))
        logged = []
        allow(Rails.logger).to receive(:info) { |message| logged << message }

        result = charge_chat

        expect(logged.join).to include('platform_ai_billing_shadow')
        expect(result[:credits]).to eq(BigDecimal('1'))
        expect(result[:shadow_credits]).to eq(BigDecimal('24.8'))
        expect(account.reload.ai_credits_used).to eq(BigDecimal('1'))
      end
    end

    it 'debits the BRL cost when enforce is on' do
      with_modified_env(
        'PLATFORM_AI_BILLING_V2_ENFORCE' => 'true',
        'PLATFORM_AI_MODEL' => 'gpt-4.1-nano',
        'PLATFORM_AI_INPUT_USD_PER_M' => '0.10',
        'PLATFORM_AI_OUTPUT_USD_PER_M' => '0.40',
        'PLATFORM_AI_PACK_PRICE_BRL' => '250',
        'PLATFORM_AI_PACK_CREDITS' => '10000'
      ) do
        PlatformAi::Billing::Config.reset!
        allow(PlatformAi::Billing::ExchangeRate).to receive(:usd_brl).and_return(BigDecimal('6.20'))

        result = charge_chat

        expect(result[:credits]).to eq(BigDecimal('24.8'))
        expect(account.reload.ai_credits_used).to eq(BigDecimal('24.8'))
      end
    end

    it 'does not debit when enforce is on and the model has no price' do
      with_modified_env(
        'PLATFORM_AI_BILLING_V2_ENFORCE' => 'true',
        'PLATFORM_AI_MODEL' => 'gpt-4.1-nano',
        'PLATFORM_AI_INPUT_USD_PER_M' => nil,
        'PLATFORM_AI_OUTPUT_USD_PER_M' => nil
      ) do
        PlatformAi::Billing::Config.reset!

        expect { charge_chat }.to raise_error(PlatformAi::Billing::UnknownModelError)
        expect(account.reload.ai_credits_used).to eq(0)
      end
    end

    it 'debits audio minutes from the transcribe price when enforce is on' do
      with_modified_env(
        'PLATFORM_AI_BILLING_V2_ENFORCE' => 'true',
        'PLATFORM_AI_PACK_PRICE_BRL' => '250',
        'PLATFORM_AI_PACK_CREDITS' => '10000',
        'PLATFORM_AI_TRANSCRIBE_USD_PER_MINUTE' => '0.003'
      ) do
        PlatformAi::Billing::Config.reset!
        allow(PlatformAi::Billing::ExchangeRate).to receive(:usd_brl).and_return(BigDecimal('6.20'))

        result = described_class.charge!(
          account: account,
          source: 'attendant',
          tokens: 0,
          audio_seconds: 60
        )

        expect(result[:credits]).to eq(BigDecimal('0.744'))
      end
    end
  end
end
