# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Conversation monitors API', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }

  def auth_headers_for(user)
    user.create_new_auth_token.except('Authorization')
  end

  def enable_monitors!
    account.enable_features!('monitores_conversa', 'atendimento_ia_nativo')
  end

  describe 'GET /api/v1/accounts/:id/conversation_monitors' do
    it 'rejects administrators when the feature is off' do
      get "/api/v1/accounts/#{account.id}/conversation_monitors",
          headers: auth_headers_for(administrator),
          as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it 'rejects agents even when the feature is on' do
      enable_monitors!

      get "/api/v1/accounts/#{account.id}/conversation_monitors",
          headers: auth_headers_for(agent),
          as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'POST /api/v1/accounts/:id/conversation_monitors' do
    it 'creates a monitor for an administrator' do
      enable_monitors!

      post "/api/v1/accounts/#{account.id}/conversation_monitors",
           params: { name: 'Atraso', condition: 'Cliente reclama de atraso' },
           headers: auth_headers_for(administrator),
           as: :json

      expect(response).to have_http_status(:created)
      expect(account.conversation_monitors.count).to eq(1)
      expect(response.parsed_body['active']).to be(true)
    end
  end

  describe 'PATCH /api/v1/accounts/:id/conversation_monitors/:id' do
    it 'clears previous matches when the condition changes' do
      enable_monitors!
      monitor = create(:conversation_monitor, account: account)
      conversation = create(:conversation, account: account)
      monitor.evaluations.create!(
        account: account,
        conversation: conversation,
        status: 'matched',
        score: 0.8,
        matched_at: Time.current,
        evaluated_at: Time.current
      )

      patch "/api/v1/accounts/#{account.id}/conversation_monitors/#{monitor.id}",
            params: { condition: 'Cliente pediu reembolso' },
            headers: auth_headers_for(administrator),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(monitor.evaluations.count).to eq(0)
    end
  end

  describe 'GET scan_estimate' do
    it 'estimates eligible resolved conversations for a date window' do
      enable_monitors!
      monitor = create(:conversation_monitor, account: account)
      inbox = create(:inbox, account: account)
      create(:conversation, account: account, inbox: inbox, status: :resolved, last_activity_at: 2.days.ago)
      create(:conversation, account: account, inbox: inbox, status: :open, last_activity_at: 2.days.ago)

      get "/api/v1/accounts/#{account.id}/conversation_monitors/#{monitor.id}/scan_estimate",
          params: { conversation_status: 'resolved', max_conversations: 50 },
          headers: auth_headers_for(administrator),
          as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['eligible_count']).to eq(1)
      expect(response.parsed_body['estimated_credits']).to be_present
    end
  end
end
