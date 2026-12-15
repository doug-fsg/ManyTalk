# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::Renewal do
  it 'gives a new account the pack credit limit' do
    PlatformAi::Billing::Config.reset!
    account = create(:account)

    expect(account.ai_credit_limit).to eq(described_class::DEFAULT_CREDITS)
  end

  it 'zeros usage and keeps the current limit' do
    account = create(:account, ai_credit_limit: 100, ai_credits_used: 25)

    described_class.reset_usage!(account)

    expect(account.reload.ai_credits_used).to eq(0)
    expect(account.ai_credit_limit).to eq(100)
  end
end
