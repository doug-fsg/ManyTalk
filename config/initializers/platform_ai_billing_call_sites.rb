# frozen_string_literal: true

Rails.application.config.to_prepare do
  memory = PlatformAi::Billing::ConversationMemoryCharge
  audio = PlatformAi::Billing::AudioTranscriberCharge

  AiAttendant::ConversationMemory.prepend(memory) unless AiAttendant::ConversationMemory.ancestors.include?(memory)
  AiAttendant::AudioTranscriber.prepend(audio) unless AiAttendant::AudioTranscriber.ancestors.include?(audio)
end
