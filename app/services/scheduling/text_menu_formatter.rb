# frozen_string_literal: true

module Scheduling
  class TextMenuFormatter
    def self.keycap(number)
      n = number.to_i
      return '🔟' if n == 10

      return unless n.between?(1, 9)

      "#{n}\uFE0F\u20E3"
    end

    def self.format(body, items, footer: nil)
      lines = []
      lines << body.to_s.strip if body.present?
      lines << '' if body.present? && items.present?

      Array(items).each_with_index do |item, index|
        title = item[:title] || item['title']
        lines << "#{keycap(index + 1)} #{title}"
      end

      hint = footer.presence || 'Digite o número da opção.'
      lines << '' if lines.any?
      lines << hint
      lines.join("\n")
    end
  end
end