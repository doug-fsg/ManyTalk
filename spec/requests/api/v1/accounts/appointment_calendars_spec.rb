# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Accounts::AppointmentCalendars' do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:admin_headers) { admin.create_new_auth_token.except('Authorization') }
  let(:agent_headers) { agent.create_new_auth_token.except('Authorization') }

  describe 'POST /api/v1/accounts/:account_id/appointment_calendars' do
    it 'allows administrators to create a calendar' do
      post "/api/v1/accounts/#{account.id}/appointment_calendars",
           params: { appointment_calendar: { name: 'Loja centro', timezone: 'America/Sao_Paulo' } },
           headers: admin_headers,
           as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['name']).to eq('Loja centro')
      expect(AppointmentCalendar.last.appointment_calendar_hours.count).to eq(7)
    end

    it 'forbids agents from creating a calendar' do
      post "/api/v1/accounts/#{account.id}/appointment_calendars",
           params: { appointment_calendar: { name: 'Loja centro' } },
           headers: agent_headers,
           as: :json

      expect(response).to have_http_status(:unauthorized).or have_http_status(:forbidden)
    end
  end

  describe 'GET /api/v1/accounts/:account_id/appointment_calendars' do
    it 'hides restricted calendars from agents who are not members' do
      create(:appointment_calendar, account: account, name: 'Pública')
      restricted = create(:appointment_calendar, :restricted, account: account, name: 'Restrita')
      create(:appointment_calendar_member, appointment_calendar: restricted, user: admin)

      get "/api/v1/accounts/#{account.id}/appointment_calendars",
          headers: agent_headers,
          as: :json

      names = response.parsed_body['payload'].map { |row| row['name'] }
      expect(names).to include('Pública')
      expect(names).not_to include('Restrita')
    end
  end
end
