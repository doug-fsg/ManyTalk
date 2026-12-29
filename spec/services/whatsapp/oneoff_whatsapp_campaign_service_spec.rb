# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Whatsapp::OneoffWhatsappCampaignService do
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
    campaign = build(
      :campaign,
      account: account,
      inbox: whatsapp_channel.inbox,
      campaign_type: :one_off,
      campaign_status: :active,
      audience: [{ 'type' => 'Contact', 'id' => '5511999990001', 'nome' => 'Maria' }],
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
    campaign.save!(validate: false)
    campaign
  end

  describe '#perform' do
    context 'when the media URL is blank' do
      let(:media_url) { '' }

      it 'raises before enqueueing contacts' do
        expect do
          described_class.new(campaign: campaign).perform
        end.to raise_error(RuntimeError, I18n.t('campaigns.whatsapp.media_url_required'))
      end
    end

    context 'when the media URL is a Meta manager page' do
      let(:media_url) { 'https://business.facebook.com/latest/whatsapp_manager/template_details/?id=1' }

      it 'raises before enqueueing contacts' do
        expect do
          described_class.new(campaign: campaign).perform
        end.to raise_error(RuntimeError, I18n.t('campaigns.whatsapp.media_url_invalid'))
      end
    end
  end
end
