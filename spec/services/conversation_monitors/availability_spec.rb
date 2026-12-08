# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationMonitors::Availability do
  let(:account) { create(:account) }

  it 'requires both monitores_conversa and atendimento_ia_nativo' do
    expect(described_class.enabled?(account)).to be(false)

    account.enable_features!('monitores_conversa')
    expect(described_class.enabled?(account)).to be(false)

    account.enable_features!('atendimento_ia_nativo')
    expect(described_class.enabled?(account)).to be(true)
  end
end
