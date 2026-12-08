# frozen_string_literal: true

module ConversationMonitors
  class ScoreParser
    def self.parse(content)
      new(content).parse
    end

    def initialize(content)
      @content = content.to_s
    end

    def parse
      scores = json['scores']
      return {} unless scores.is_a?(Hash)

      scores.each_with_object({}) do |(id, value), result|
        number = Float(value)
        next unless number.finite? && number.between?(0, 1)

        result[id.to_s] = number
      rescue ArgumentError, TypeError
        next
      end
    end

    private

    def json
      start_index = @content.index('{')
      end_index = @content.rindex('}')
      return {} if start_index.nil? || end_index.nil? || end_index <= start_index

      JSON.parse(@content[start_index..end_index])
    rescue JSON::ParserError
      {}
    end
  end
end
