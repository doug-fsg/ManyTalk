# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Campaign do
  describe 'associations' do
    it { is_expected.to belong_to(:account) }
    it { is_expected.to belong_to(:inbox) }
  end

  describe '.before_create' do
    let(:account) { create(:account) }
    let(:website_channel) { create(:channel_widget, account: account) }
    let(:website_inbox) { create(:inbox, channel: website_channel, account: account) }
    let(:campaign) { build(:campaign, inbox: website_inbox, display_id: nil, trigger_rules: { url: 'https://test.com' }) }

    before do
      campaign.save!
      campaign.reload
    end

    it 'runs before_create callbacks' do
      expect(campaign.display_id).to eq(1)
    end
  end

  context 'when Inbox other then Website or Twilio SMS' do
    before do
      stub_request(:post, /graph.facebook.com/)
    end

    let!(:facebook_channel) { create(:channel_facebook_page) }
    let!(:facebook_inbox) { create(:inbox, channel: facebook_channel) }
    let(:campaign) { build(:campaign, inbox: facebook_inbox) }

    it 'would not save the campaigns' do
      expect(campaign.save).to be false
      expect(campaign.errors.full_messages.first).to eq 'Inbox Unsupported Inbox type'
    end
  end

  context 'when a campaign is completed' do
    let(:account) { create(:account) }
    let(:web_widget) { create(:channel_widget, account: account) }
    let!(:campaign) { create(:campaign, inbox: web_widget.inbox, campaign_status: :completed, trigger_rules: { url: 'https://test.com' }) }

    it 'would prevent further updates' do
      campaign.title = 'new name'
      expect(campaign.save).to be false
      expect(campaign.errors.full_messages.first).to eq 'Status The campaign is already completed'
    end

    it 'can be deleted' do
      campaign.destroy!
      expect(described_class.exists?(campaign.id)).to be false
    end

    it 'cant be triggered' do
      expect(Twilio::OneoffSmsCampaignService).not_to receive(:new).with(campaign: campaign)
      expect(campaign.trigger!).to be_nil
    end
  end

  describe 'ensure_correct_campaign_attributes' do
    context 'when Twilio SMS campaign' do
      let!(:twilio_sms) { create(:channel_twilio_sms) }
      let!(:twilio_inbox) { create(:inbox, channel: twilio_sms) }
      let(:campaign) { build(:campaign, inbox: twilio_inbox) }

      it 'only saves campaign type as oneoff and wont leave scheduled_at empty' do
        campaign.campaign_type = 'ongoing'
        campaign.save!
        expect(campaign.reload.campaign_type).to eq 'one_off'
        expect(campaign.scheduled_at.present?).to be true
      end

      it 'calls twilio service on trigger!' do
        sms_service = double
        expect(Twilio::OneoffSmsCampaignService).to receive(:new).with(campaign: campaign).and_return(sms_service)
        expect(sms_service).to receive(:perform)
        campaign.save!
        campaign.trigger!
      end
    end

    context 'when SMS campaign' do
      let!(:sms_channel) { create(:channel_sms) }
      let!(:sms_inbox) { create(:inbox, channel: sms_channel) }
      let(:campaign) { build(:campaign, inbox: sms_inbox) }

      it 'only saves campaign type as oneoff and wont leave scheduled_at empty' do
        campaign.campaign_type = 'ongoing'
        campaign.save!
        expect(campaign.reload.campaign_type).to eq 'one_off'
        expect(campaign.scheduled_at.present?).to be true
      end

      it 'calls sms service on trigger!' do
        sms_service = double
        expect(Sms::OneoffSmsCampaignService).to receive(:new).with(campaign: campaign).and_return(sms_service)
        expect(sms_service).to receive(:perform)
        campaign.save!
        campaign.trigger!
      end
    end

    context 'when Website campaign' do
      let(:campaign) { build(:campaign) }

      it 'only saves campaign type as ongoing' do
        campaign.campaign_type = 'one_off'
        campaign.save!
        expect(campaign.reload.campaign_type).to eq 'ongoing'
      end
    end
  end

  describe 'validate_exclusive_audience' do
    let(:account) { create(:account) }
    let(:api_channel) { create(:channel_api, account: account) }
    let(:api_inbox) { api_channel.inbox }

    it 'rejects mixed label and contact audience for one-off campaigns' do
      campaign = build(
        :campaign,
        account: account,
        inbox: api_inbox,
        audience: [
          { 'id' => 1, 'type' => 'Label' },
          { 'id' => '5511999999999', 'type' => 'Contact' }
        ]
      )

      expect(campaign).not_to be_valid
      expect(campaign.errors[:audience]).to include('cannot mix labels and contacts')
    end

    it 'allows audience with only labels' do
      campaign = build(
        :campaign,
        account: account,
        inbox: api_inbox,
        audience: [{ 'id' => 1, 'type' => 'Label' }]
      )

      expect(campaign).to be_valid
    end
  end

  describe 'validate_whatsapp_template_campaign' do
    let(:account) { create(:account) }
    let(:whatsapp_channel) do
      create(
        :channel_whatsapp,
        account: account,
        provider: 'whatsapp_cloud',
        sync_templates: false,
        validate_provider_config: false
      )
    end
    let(:whatsapp_inbox) { whatsapp_channel.inbox }

    it 'requires template_params for WhatsApp one-off campaigns' do
      campaign = build(
        :campaign,
        account: account,
        inbox: whatsapp_inbox,
        trigger_rules: { 'send_mode' => 'template_only' }
      )

      expect(campaign).not_to be_valid
      expect(campaign.errors[:base]).to include('WhatsApp campaigns require an approved template')
    end

    it 'rejects macros on WhatsApp campaigns' do
      campaign = build(
        :campaign,
        account: account,
        inbox: whatsapp_inbox,
        trigger_rules: {
          'send_mode' => 'template_only',
          'macro_id' => 1,
          'template_params' => { 'name' => 'hello_world' }
        }
      )

      expect(campaign).not_to be_valid
      expect(campaign.errors[:base]).to include('Macros are not allowed for WhatsApp campaigns')
    end

    context 'when the template has a media header' do
      let(:whatsapp_channel) do
        create(
          :channel_whatsapp,
          account: account,
          provider: 'whatsapp_cloud',
          sync_templates: false,
          validate_provider_config: false,
          message_templates: [
            {
              'name' => 'promo_banner',
              'language' => 'pt_BR',
              'status' => 'approved',
              'components' => [
                { 'type' => 'HEADER', 'format' => 'IMAGE' },
                { 'type' => 'BODY', 'text' => 'Olá {{1}}' }
              ]
            }
          ]
        )
      end

      def build_media_campaign(media_url)
        build(
          :campaign,
          account: account,
          inbox: whatsapp_inbox,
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

      it 'rejects a blank media URL' do
        campaign = build_media_campaign('')

        expect(campaign).not_to be_valid
        expect(campaign.errors[:base]).to include(I18n.t('campaigns.whatsapp.media_url_required'))
      end

      it 'rejects a Meta manager preview URL' do
        campaign = build_media_campaign(
          'https://business.facebook.com/latest/whatsapp_manager/template_details/?id=1'
        )

        expect(campaign).not_to be_valid
        expect(campaign.errors[:base]).to include(I18n.t('campaigns.whatsapp.media_url_invalid'))
      end

      it 'accepts a public media file URL' do
        campaign = build_media_campaign('https://cdn.example.com/banner.jpg')

        expect(campaign).to be_valid
      end
    end
  end
end
