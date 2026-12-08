# frozen_string_literal: true

module ConversationMonitors
  class Availability
    FEATURE_NAME = 'monitores_conversa'
    NATIVE_AI_FEATURE = 'atendimento_ia_nativo'

    def self.enabled?(account)
      return false if account.blank?

      account.feature_enabled?(FEATURE_NAME) && account.feature_enabled?(NATIVE_AI_FEATURE)
    end
  end
end
