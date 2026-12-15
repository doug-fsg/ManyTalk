# frozen_string_literal: true

require 'rails_helper'
require 'sentry-ruby'

RSpec.describe PlatformAi::Billing::SentryReporter do
  let(:account) { create(:account) }

  around do |example|
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Sentry.init { |config| config.dsn = 'https://example@o0.ingest.sentry.io/0' }
    with_modified_env('SENTRY_DSN' => 'https://example@o0.ingest.sentry.io/0') { example.run }
  ensure
    Rails.cache = original_cache
  end

  it 'does not call Sentry without DSN' do
    expect(Sentry).not_to receive(:capture_message)

    with_modified_env('SENTRY_DSN' => nil) do
      described_class.report_message('platform_ai_test', level: :error)
    end
  end

  it 'sends a message with billing tags' do
    expect(Sentry).to receive(:capture_message).with('platform_ai_margin_warning', level: :warning)

    described_class.report_message(
      'platform_ai_margin_warning',
      level: :warning,
      tags: { platform_ai_billing: 'reconciliation' },
      context: { estimated_brl: '1.0' }
    )
  end

  it 'reports enforce blocks only when v2 enforce is active' do
    with_modified_env('PLATFORM_AI_BILLING_V2_ENFORCE' => 'false') do
      PlatformAi::Billing::Config.reset!
      expect(Sentry).not_to receive(:capture_exception)

      described_class.report_enforce_block!(
        PlatformAi::Billing::UnknownModelError.new('modelo sem preço'),
        account: account,
        source: 'attendant',
        model: 'gpt-test'
      )
    end
  end

  it 'deduplicates low-frequency warnings' do
    Rails.cache.clear
    expect(Sentry).to receive(:capture_message).once

    2.times do
      described_class.report_once('usd_brl_fallback') do
        described_class.report_message('platform_ai_usd_brl_fallback', level: :warning)
      end
    end
  end
end