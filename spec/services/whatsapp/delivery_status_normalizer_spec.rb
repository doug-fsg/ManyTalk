# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Whatsapp::DeliveryStatusNormalizer do
  describe '.normalize' do
    it 'maps played to read' do
      expect(described_class.normalize('played')).to eq('read')
    end

    %w[sent delivered read failed].each do |status|
      it "passes through #{status}" do
        expect(described_class.normalize(status)).to eq(status)
      end
    end

    it 'returns nil for unknown Meta status values' do
      expect(described_class.normalize('unknown')).to be_nil
    end
  end
end