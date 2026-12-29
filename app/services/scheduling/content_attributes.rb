# frozen_string_literal: true

module Scheduling
  module ContentAttributes
    module_function

    def normalize(attrs)
      parsed = parse(attrs)
      return {}.with_indifferent_access unless parsed.is_a?(Hash)

      parsed.with_indifferent_access
    rescue JSON::ParserError, TypeError
      {}.with_indifferent_access
    end

    def persist!(message, extra)
      return if message.blank?

      attrs = normalize(message.content_attributes).merge(normalize(extra).compact)
      message.update!(content_attributes: attrs.to_h)
      message
    end

    def parse(attrs)
      return JSON.parse(attrs) if attrs.is_a?(String)
      return attrs.to_unsafe_h if attrs.respond_to?(:to_unsafe_h)
      return attrs.to_h if attrs.respond_to?(:to_h)

      attrs
    end
    module_function :parse
  end
end
