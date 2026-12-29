# frozen_string_literal: true

module Scheduling
  class TextMenuReply
    MENU_LOOKBACK = 40

    def self.resolve(conversation:, message:, node_id:, baseline_at: nil)
      index = parse_choice_index(message&.content.to_s)
      return if index.blank?

      menu_message = find_menu_message(conversation, node_id, baseline_at)
      return if menu_message.blank?

      attrs = ContentAttributes.normalize(menu_message.content_attributes)
      items = attrs[:items]
      return if items.blank?

      item = Array(items)[index - 1]
      return if item.blank?

      item = ContentAttributes.normalize(item)
      item[:value]
    end

    def self.parse_choice_index(text)
      stripped = text.to_s.strip
      return if stripped.blank?

      return 10 if stripped.start_with?('🔟')

      keycap_match = stripped.match(/\A([1-9])\uFE0F?\u20E3?/)
      return keycap_match[1].to_i if keycap_match

      digit_match = stripped.match(/\A([1-9]|10)(?:\D|$)/)
      return digit_match[1].to_i if digit_match

      nil
    end

    def self.find_menu_message(conversation, node_id, baseline_at)
      scope = conversation.messages.unscope(:order).where(message_type: :outgoing)
      scope = scope.where('messages.created_at >= ?', baseline_at) if baseline_at.present?
      scope.reorder(created_at: :desc, id: :desc).limit(MENU_LOOKBACK).detect do |menu_message|
        scheduling_menu_message?(menu_message, node_id)
      end
    end
    private_class_method :find_menu_message

    def self.scheduling_menu_message?(menu_message, node_id)
      attrs = ContentAttributes.normalize(menu_message.content_attributes)
      items = Array(attrs[:items])
      return false if items.blank?

      flagged = ActiveModel::Type::Boolean.new.cast(attrs[:scheduling_text_menu])
      scheduling_values = items.any? { |item| item_value(item).start_with?('sched:') }
      return false unless flagged || scheduling_values

      stored_node = attrs[:workflow_node_id].to_s
      stored_node.blank? || stored_node == node_id.to_s
    end
    private_class_method :scheduling_menu_message?

    def self.item_value(item)
      ContentAttributes.normalize(item)[:value].to_s
    end
    private_class_method :item_value
  end
end
