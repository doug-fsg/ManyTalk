# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::ScoreParser do
  it 'reads scores from a JSON object and ignores invalid values' do
    content = 'resultado {"scores":{"12":0.82,"13":"alto","14":1.4,"15":0}}'

    scores = described_class.parse(content)
    expect(scores.keys).to eq(%w[12 15])
    expect(scores['12']).to be_within(0.001).of(0.82)
    expect(scores['15']).to eq(0.0)
  end

  it 'returns an empty hash when the model response is not JSON' do
    expect(described_class.parse('sem json')).to eq({})
  end
end
