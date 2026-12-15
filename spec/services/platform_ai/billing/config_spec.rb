# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::Config do
  around do |example|
    described_class.reset!
    example.run
    described_class.reset!
  end

  describe '.brl_per_credit' do
    it 'divides the internal pack price by the pack credits' do
      with_modified_env('PLATFORM_AI_PACK_PRICE_BRL' => '250', 'PLATFORM_AI_PACK_CREDITS' => '10000') do
        expect(described_class.brl_per_credit).to eq(BigDecimal('0.025'))
      end
    end

    it 'returns nil when the pack credits are zero' do
      with_modified_env('PLATFORM_AI_PACK_PRICE_BRL' => '250', 'PLATFORM_AI_PACK_CREDITS' => '0') do
        expect(described_class.brl_per_credit).to be_nil
      end
    end
  end

  describe '.price_for' do
    it 'returns token prices only for the configured model' do
      with_modified_env(
        'PLATFORM_AI_MODEL' => 'gpt-4.1-nano',
        'PLATFORM_AI_INPUT_USD_PER_M' => '0.10',
        'PLATFORM_AI_OUTPUT_USD_PER_M' => '0.40'
      ) do
        expect(described_class.price_for('gpt-4.1-nano')).to eq(
          input_usd_per_m: BigDecimal('0.10'),
          output_usd_per_m: BigDecimal('0.40')
        )
        expect(described_class.price_for('gpt-4o')).to be_nil
        expect(described_class.price_for('gpt-4.1-nano-2025-01-01')).to eq(
          input_usd_per_m: BigDecimal('0.10'),
          output_usd_per_m: BigDecimal('0.40')
        )
      end
    end
  end

  describe '.usd_brl_refresh_hours' do
    it 'defaults to 24 hours when the env is blank or invalid' do
      with_modified_env('PLATFORM_AI_USD_BRL_REFRESH_HOURS' => nil) do
        expect(described_class.usd_brl_refresh_hours).to eq(24)
      end

      described_class.reset!
      with_modified_env('PLATFORM_AI_USD_BRL_REFRESH_HOURS' => 'semana') do
        expect(described_class.usd_brl_refresh_hours).to eq(24)
      end
    end
  end

  describe 'process memo' do
    it 'keeps the first env read until the process id changes' do
      with_modified_env('PLATFORM_AI_USD_BRL' => '6.20') do
        expect(described_class.usd_brl_fallback).to eq(BigDecimal('6.20'))
        ENV['PLATFORM_AI_USD_BRL'] = '5.00'
        expect(described_class.usd_brl_fallback).to eq(BigDecimal('6.20'))

        described_class.instance_variable_set(:@pid, 0)
        expect(described_class.usd_brl_fallback).to eq(BigDecimal('5.00'))
      end
    end
  end

  describe '.shadow? and .enforce?' do
    it 'enforces billing when the flag is absent' do
      described_class.reset!
      with_modified_env('PLATFORM_AI_BILLING_V2_ENFORCE' => nil) do
        described_class.reset!
        expect(described_class.enforce?).to be(true)
      end
    end

    it 'reads the rollout flags' do
      with_modified_env('PLATFORM_AI_BILLING_V2_SHADOW' => 'true', 'PLATFORM_AI_BILLING_V2_ENFORCE' => 'false') do
        expect(described_class.shadow?).to be(true)
        expect(described_class.enforce?).to be(false)
      end
    end
  end
end
