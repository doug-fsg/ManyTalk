# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PlatformAi::Billing::BcbQuote do
  describe '.fetch' do
    it 'reads cotacaoVenda from the first day that has a quote' do
      client = double
      empty = double(success?: true, parsed_response: { 'value' => [] })
      filled = double(success?: true, parsed_response: { 'value' => [{ 'cotacaoVenda' => 5.4321 }] })
      allow(client).to receive(:get).and_return(empty, filled)

      expect(described_class.fetch(date: Date.new(2026, 12, 14), client: client)).to eq(BigDecimal('5.4321'))
      expect(client).to have_received(:get).twice
    end

    it 'returns nil when the BCB request fails' do
      client = double
      allow(client).to receive(:get).and_raise(Timeout::Error)

      expect(described_class.fetch(date: Date.new(2026, 12, 14), client: client)).to be_nil
    end
  end
end
