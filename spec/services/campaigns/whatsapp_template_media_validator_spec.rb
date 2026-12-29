# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Campaigns::WhatsappTemplateMediaValidator do
  let(:account) { create(:account) }
  let(:template) do
    {
      'name' => 'promo_banner',
      'language' => 'pt_BR',
      'status' => 'approved',
      'components' => [
        { 'type' => 'HEADER', 'format' => 'IMAGE' },
        { 'type' => 'BODY', 'text' => 'Olá {{1}}' }
      ]
    }
  end
  let(:whatsapp_channel) do
    create(
      :channel_whatsapp,
      account: account,
      provider: 'whatsapp_cloud',
      sync_templates: false,
      validate_provider_config: false,
      message_templates: [template]
    )
  end
  let(:campaign) do
    build(
      :campaign,
      account: account,
      inbox: whatsapp_channel.inbox,
      trigger_rules: {
        'send_mode' => 'template_only',
        'template_params' => {
          'name' => 'promo_banner',
          'language' => 'pt_BR',
          'processed_params' => {
            'header' => { 'media_url' => media_url, 'media_type' => 'image' },
            'body' => { '1' => 'Maria' }
          }
        }
      }
    )
  end

  describe '#error_message' do
    context 'when media_url is blank' do
      let(:media_url) { '' }

      it 'returns the required error' do
        expect(described_class.new(campaign: campaign).error_message)
          .to eq(I18n.t('campaigns.whatsapp.media_url_required'))
      end
    end

    context 'when media_url is a Meta manager page' do
      let(:media_url) { 'https://business.facebook.com/latest/whatsapp_manager/template_details/?id=1' }

      it 'returns the invalid URL error' do
        expect(described_class.new(campaign: campaign).error_message)
          .to eq(I18n.t('campaigns.whatsapp.media_url_invalid'))
      end
    end

    context 'when media_url is a public file URL' do
      let(:media_url) { 'https://cdn.example.com/banner.jpg' }

      it 'returns nil' do
        expect(described_class.new(campaign: campaign).error_message).to be_nil
      end
    end
  end
end
