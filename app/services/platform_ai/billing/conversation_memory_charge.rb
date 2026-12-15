# frozen_string_literal: true

module PlatformAi
  module Billing
    # conversation_memory.rb is root-owned in this checkout, so the charge
    # swap lives here and is prepended over refresh_summary.
    module ConversationMemoryCharge
      private

      def refresh_summary(older, previous)
        lines = older.filter_map { |message| AiAttendant::HistoryMapper.map_message(message) }.map do |item|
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
        UsageCharge.charge!(
          account: conversation.account,
          source: 'attendant',
          tokens: tokens,
          model: response[:model],
          prompt_tokens: response[:prompt_tokens],
          completion_tokens: response[:completion_tokens]
        )
        response[:content].to_s.strip.presence
      rescue UnknownModelError => e
        SentryReporter.report_enforce_block!(
          e,
          account: conversation.account,
          source: 'attendant',
          model: PlatformAi::Billing::Config.model
        )
        raise
      rescue StandardError => e
        Rails.logger.error("ai_attendant_memory_failed error=#{e.class} conversation_id=#{conversation.id}")
        nil
      end
    end
  end
end
