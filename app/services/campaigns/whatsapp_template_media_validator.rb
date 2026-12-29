# frozen_string_literal: true

class Campaigns::WhatsappTemplateMediaValidator
  MEDIA_HEADER_FORMATS = %w[IMAGE VIDEO DOCUMENT].freeze
  BLOCKED_HOSTS = %w[
    business.facebook.com
    facebook.com
    business.whatsapp.com
    web.whatsapp.com
    whatsapp.com
  ].freeze

  pattr_initialize [:campaign!]

  def valid?
    error_message.blank?
  end

  def error_message
    return if template.blank?
    return unless media_header?
    return I18n.t('campaigns.whatsapp.media_url_required') if media_url.blank?
    return I18n.t('campaigns.whatsapp.media_url_invalid') unless valid_public_media_url?(media_url)

    nil
  end

  private

  def template_params
    campaign.trigger_rules&.dig('template_params') || {}
  end

  def processed_params
    template_params['processed_params'] || {}
  end

  def header_params
    header = processed_params['header']
    header.is_a?(Hash) ? header : {}
  end

  def media_url
    header_params['media_url'].to_s.strip
  end

  def template
    return @template if defined?(@template)

    templates = campaign.inbox&.channel.try(:message_templates)
    @template = Array(templates).find do |item|
      item['name'] == template_params['name'] &&
        item['language']&.downcase == template_params['language']&.downcase
    end
  end

  def media_header?
    header = Array(template['components']).find { |component| component['type'] == 'HEADER' }
    MEDIA_HEADER_FORMATS.include?(header&.dig('format')&.upcase)
  end

  def valid_public_media_url?(url)
    uri = URI.parse(url)
    return false unless uri.is_a?(URI::HTTP) && uri.host.present?
    return false if blocked_host?(uri.host)
    return false if uri.path.to_s.downcase.include?('whatsapp_manager')

    true
  rescue URI::InvalidURIError
    false
  end

  def blocked_host?(host)
    normalized = host.downcase
    BLOCKED_HOSTS.any? { |blocked| normalized == blocked || normalized.end_with?(".#{blocked}") }
  end
end
