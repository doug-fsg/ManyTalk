# frozen_string_literal: true

class Campaigns::WhatsappTemplateBodyRenderer
  VARIABLE_REGEX = /\{\{([^}]+)\}\}/.freeze

  pattr_initialize [:channel!, :template_params!]

  def render
    body_text = template_body_text
    return '' if body_text.blank?

    render_body(body_text, body_values)
  end

  private

  def template
    return @template if defined?(@template)

    templates = channel.try(:message_templates)
    @template = Array(templates).find do |item|
      item['name'] == template_params['name'] &&
        item['language']&.downcase == template_params['language']&.downcase
    end
  end

  def template_body_text
    components = template&.dig('components')
    return if components.blank?

    body = components.find { |component| component['type'] == 'BODY' }
    body&.dig('text')
  end

  def processed_params
    template_params['processed_params']
  end

  def body_values
    params = processed_params
    return {} unless params.is_a?(Hash)

    body = params['body'] || params[:body]
    return stringify_keys(body) if body.is_a?(Hash)

    stringify_keys(params)
  end

  def stringify_keys(hash)
    hash.each_with_object({}) do |(key, value), memo|
      memo[key.to_s] = value
    end
  end

  def render_body(body_text, values)
    body_text.gsub(VARIABLE_REGEX) do
      key = Regexp.last_match(1).strip
      value = values[key]
      value.present? ? value.to_s : "{{#{key}}}"
    end
  end
end
