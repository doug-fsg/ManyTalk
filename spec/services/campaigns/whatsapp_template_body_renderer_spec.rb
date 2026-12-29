# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Campaigns::WhatsappTemplateBodyRenderer do
  let(:template) do
    {
      'name' => 'promo_banner',
      'language' => 'pt_BR',
      'status' => 'approved',
      'components' => [
        { 'type' => 'HEADER', 'format' => 'IMAGE' },
        { 'type' => 'BODY', 'text' => 'Olá {{1}}, sua oferta chegou.' }
      ]
    }
  end
  let(:channel) do
    create(
      :channel_whatsapp,
      provider: 'whatsapp_cloud',
      sync_templates: false,
      validate_provider_config: false,
      message_templates: [template]
    )
  end

  def render_with(processed_params)
    described_class.new(
      channel: channel,
      template_params: {
        'name' => 'promo_banner',
        'language' => 'pt_BR',
        'processed_params' => processed_params
      }
    ).render
  end

  it 'renders the body with interpolated variables and ignores media header hashes' do
    content = render_with(
      'header' => { 'media_url' => 'https://cdn.example.com/banner.jpg', 'media_type' => 'image' },
      'body' => { '1' => 'Maria' }
    )

    expect(content).to eq('Olá Maria, sua oferta chegou.')
    expect(content).not_to include('media_url')
  end

  it 'keeps the placeholder when a body value is blank' do
    content = render_with('body' => { '1' => '' })

    expect(content).to eq('Olá {{1}}, sua oferta chegou.')
  end

  it 'supports legacy flat processed_params' do
    content = render_with('1' => 'João')

    expect(content).to eq('Olá João, sua oferta chegou.')
  end

  it 'returns the static body when the template has no variables' do
    template['components'] = [{ 'type' => 'BODY', 'text' => 'Bem-vindo à loja.' }]
    channel.update!(message_templates: [template])

    expect(render_with({})).to eq('Bem-vindo à loja.')
  end

  it 'returns an empty string when the template is missing' do
    content = described_class.new(
      channel: channel,
      template_params: { 'name' => 'missing', 'language' => 'pt_BR' }
    ).render

    expect(content).to eq('')
  end
end
