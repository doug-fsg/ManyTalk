# frozen_string_literal: true

module AiAttendant
  # Keeps the latest turns verbatim and folds older turns into a short summary.
  # The summary is reused until new messages fall outside the recent window.
  class ConversationMemory
    RECENT_LIMIT = 12
    LOOKBACK = 48
    MEMORY_KEY = ConversationState::MEMORY_KEY

    Window = Struct.new(:summary, :history, keyword_init: true)

    def self.build(conversation:, exclude_ids: [])
      new(conversation: conversation, exclude_ids: exclude_ids).build
    end

    def initialize(conversation:, exclude_ids:)
      @conversation = conversation
      @exclude_ids = Array(exclude_ids)
    end

    def build
      messages = load_messages
      recent = messages.last(RECENT_LIMIT)
      older = messages.first(messages.size - recent.size)
      summary = summary_for(older)
      Window.new(summary: summary, history: recent.filter_map { |message| HistoryMapper.map_message(message) })
    end

    private

    attr_reader :conversation, :exclude_ids

    def load_messages
      conversation.messages
                  .includes(:sender)
                  .where(private: false, message_type: %i[incoming outgoing])
                  .where.not(id: exclude_ids)
                  .reorder(created_at: :desc, id: :desc)
                  .limit(LOOKBACK)
                  .to_a
                  .reverse
    end

    def summary_for(older)
      return if older.blank?

      covered_id = older.last.id
      stored = stored_memory
      return stored['summary'] if stored['covered_until_id'].to_i == covered_id && stored['summary'].present?
      return stored['summary'] unless PlatformAi::QuotaGuard.allow?(account: conversation.account)

      text = refresh_summary(older, stored['summary'])
      return stored['summary'] if text.blank?

      ConversationState.write_memory!(
        conversation,
        { 'summary' => text, 'covered_until_id' => covered_id }
      )
      text
    end

    def stored_memory
      raw = conversation.additional_attributes
      memory = raw.is_a?(Hash) ? raw.stringify_keys[MEMORY_KEY] : nil
      memory.is_a?(Hash) ? memory.stringify_keys : {}
    end

    def refresh_summary(older, previous)
      lines = older.filter_map { |message| HistoryMapper.map_message(message) }.map do |item|
        speaker = item[:role] == 'assistant' ? 'Atendente' : 'Cliente'
        "#{speaker}: #{item[:content].to_s.truncate(400)}"
      end
      return if lines.blank?

      prompt = []
      prompt << "Resumo anterior:\n#{previous}" if previous.present?
      prompt << "Mensagens:\n#{lines.join("\n")}"
      response = PlatformAi::ChatClient.complete(
        messages: [
          {
            role: 'system',
            content: 'Resuma a conversa de atendimento em até 8 linhas, em português. Guarde nomes, pedidos, dados e pendências. Não invente.'
          },
          { role: 'user', content: prompt.join("\n\n").truncate(6000) }
        ]
      )
      tokens = response[:total_tokens].to_i
      credits = tokens.to_d / AiAttendant::ChatService::TOKENS_PER_CREDIT
      PlatformAi::QuotaGuard.charge!(
        account: conversation.account,
        credits: credits,
        source: 'attendant',
        tokens: tokens
      )
      response[:content].to_s.strip.presence
    rescue StandardError => e
      Rails.logger.error("ai_attendant_memory_failed error=#{e.class} conversation_id=#{conversation.id}")
      nil
    end
  end
end
