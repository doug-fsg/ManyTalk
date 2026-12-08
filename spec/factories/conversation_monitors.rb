# frozen_string_literal: true

FactoryBot.define do
  factory :conversation_monitor do
    account
    name { 'Reclamação de atraso' }
    condition { 'O cliente reclama de atraso na entrega' }
    threshold { 0.6 }
  end
end
