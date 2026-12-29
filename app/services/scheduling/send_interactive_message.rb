# frozen_string_literal: true

module Scheduling
  class SendInteractiveMessage
    pattr_initialize [:conversation!, :content!, :items!, :workflow, :node_id, :menu_footer]

    def perform
      send_text_numbered_menu
    end

    private

    def send_text_numbered_menu
      body = TextMenuFormatter.format(content, items, footer: menu_footer)
      params = ActionController::Parameters.new(
        content: body,
        message_type: 'outgoing',
        private: false,
        content_attributes: {
          items: items,
          scheduling_text_menu: true,
          workflow_id: workflow&.id,
          workflow_node_id: node_id
        }.compact
      )
      message = Messages::MessageBuilder.new(nil, conversation, params).perform
      persist_menu_attributes!(message)
    end

    def persist_menu_attributes!(message)
      ContentAttributes.persist!(
        message,
        items: items,
        scheduling_text_menu: true,
        workflow_id: workflow&.id,
        workflow_node_id: node_id
      )
    end
  end
end
