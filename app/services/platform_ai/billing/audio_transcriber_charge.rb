# frozen_string_literal: true

module PlatformAi
  module Billing
    # audio_transcriber.rb is root-owned in this checkout, so the charge
    # swap lives here and is prepended over call.
    module AudioTranscriberCharge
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
            AiAttendant::AudioTranscriber::API_URL,
            headers: { 'Authorization' => "Bearer #{ENV.fetch('OPENAI_API_KEY')}" },
            body: {
              model: ENV['PLATFORM_AI_TRANSCRIBE_MODEL'].presence || AiAttendant::AudioTranscriber::DEFAULT_MODEL,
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

        credits = UsageCharge.charge!(
          account: message.account,
          source: 'attendant',
          tokens: 0,
          model: ENV['PLATFORM_AI_TRANSCRIBE_MODEL'].presence || AiAttendant::AudioTranscriber::DEFAULT_MODEL,
          audio_seconds: body.dig('usage', 'seconds')
        )[:credits]
        AiAttendant::AudioTranscriber::Result.new(text: text, credits: credits)
      rescue UnknownModelError => e
        SentryReporter.report_enforce_block!(
          e,
          account: message.account,
          source: 'attendant',
          model: ENV['PLATFORM_AI_TRANSCRIBE_MODEL'].presence || AiAttendant::AudioTranscriber::DEFAULT_MODEL
        )
        raise
      rescue StandardError => e
        Rails.logger.error("ai_attendant_transcribe_failed error=#{e.class} message_id=#{message.id}")
        nil
      end
    end
  end
end
