# frozen_string_literal: true

module AiAttendant
  # gpt-4o-mini-transcribe is the lowest-priced OpenAI speech-to-text model.
  class AudioTranscriber
    API_URL = 'https://api.openai.com/v1/audio/transcriptions'
    DEFAULT_MODEL = 'gpt-4o-mini-transcribe'
    # About one chat-credit per 10 minutes. Short notes stay well under 1 credit.
    CREDITS_PER_MINUTE = BigDecimal('0.1')

    Result = Struct.new(:text, :credits, keyword_init: true)

    def self.call(message:)
      new(message).call
    end

    def initialize(message)
      @message = message
    end

    def call
      attachment = message.attachments.find { |item| item.audio? && item.file.attached? }
      return if attachment.blank?

      blob = attachment.file.blob
      extension = File.extname(blob.filename.to_s).presence || '.ogg'
      body = nil
      Tempfile.create(['ai-audio', extension]) do |file|
        file.binmode
        file.write(blob.download)
        file.rewind
        response = HTTParty.post(
          API_URL,
          headers: { 'Authorization' => "Bearer #{ENV.fetch('OPENAI_API_KEY')}" },
          body: {
            model: ENV['PLATFORM_AI_TRANSCRIBE_MODEL'].presence || DEFAULT_MODEL,
            file: file,
            language: 'pt'
          },
          multipart: true,
          timeout: 60
        )
        return unless response.success?

        body = response.parsed_response
        body = JSON.parse(response.body) unless body.is_a?(Hash)
      end

      text = body['text'].to_s.strip
      return if text.blank?

      credits = credits_for(body)
      PlatformAi::QuotaGuard.charge!(
        account: message.account,
        credits: credits,
        source: 'attendant',
        tokens: 0
      )
      Result.new(text: text, credits: credits)
    rescue StandardError => e
      Rails.logger.error("ai_attendant_transcribe_failed error=#{e.class} message_id=#{message.id}")
      nil
    end

    private

    attr_reader :message

    def credits_for(body)
      seconds = body.dig('usage', 'seconds').to_f
      seconds = 6 if seconds <= 0
      [(CREDITS_PER_MINUTE * seconds / 60).round(4), BigDecimal('0.01')].max
    end
  end
end
