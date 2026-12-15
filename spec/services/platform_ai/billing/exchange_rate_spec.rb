# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::ExchangeRate do
  around do |example|
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    PlatformAi::Billing::Config.reset!
    with_modified_env('PLATFORM_AI_USD_BRL' => '6.20', 'PLATFORM_AI_USD_BRL_REFRESH_HOURS' => '24') do
      example.run
    end
  ensure
    Rails.cache = original
    PlatformAi::Billing::Config.reset!
  end

  describe '.usd_brl' do
    it 'returns the cached BCB rate without calling the BCB again' do
      Rails.cache.write(described_class::CACHE_KEY, { 'source' => 'bcb', 'rate' => '5.50' })

      expect(PlatformAi::Billing::BcbQuote).not_to receive(:fetch)
      expect(described_class.usd_brl).to eq(BigDecimal('5.50'))
    end

    it 'stores a successful BCB quote until the refresh window ends' do
      expect(PlatformAi::Billing::BcbQuote).to receive(:fetch).once.and_return(BigDecimal('5.4321'))

      expect(described_class.usd_brl).to eq(BigDecimal('5.4321'))
      expect(described_class.usd_brl).to eq(BigDecimal('5.4321'))
    end

    it 'uses the env fallback when the BCB fails and does not retry inside the window' do
      expect(PlatformAi::Billing::BcbQuote).to receive(:fetch).once.and_return(nil)

      expect(described_class.usd_brl).to eq(BigDecimal('6.20'))
      expect(described_class.usd_brl).to eq(BigDecimal('6.20'))
      expect(Rails.cache.read(described_class::CACHE_KEY)).to include('source' => 'fallback')
    end

    it 'uses the env fallback when another worker already holds the fetch lock' do
      allow(Rails.cache).to receive(:write).and_wrap_original do |method, key, *args, **kwargs|
        key == described_class::LOCK_KEY ? false : method.call(key, *args, **kwargs)
      end
      expect(PlatformAi::Billing::BcbQuote).not_to receive(:fetch)

      expect(described_class.usd_brl).to eq(BigDecimal('6.20'))
    end
  end
end
