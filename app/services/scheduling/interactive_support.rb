# frozen_string_literal: true

module Scheduling
  module InteractiveSupport
    # O agendamento usa menu numerado em texto em todos os canais.
    # O contato responde com o número da opção, sem botões ou lista interativa.
    def self.meta_interactive_lists_supported?(_conversation)
      false
    end
  end
end
