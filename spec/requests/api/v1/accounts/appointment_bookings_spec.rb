# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Accounts::AppointmentBookings' do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:admin_headers) { admin.create_new_auth_token.except('Authorization') }
  let(:calendar) { create(:appointment_calendar, account: account) }
  let(:contact) { create(:contact, account: account) }

  def next_weekday_slot
    zone = calendar.zone
    date = zone.today + 2.days
    date += 1.day while date.saturday? || date.sunday?
    zone.local(date.year, date.month, date.day, 10, 0)
  end

  it 'creates and cancels a booking' do
    post "/api/v1/accounts/#{account.id}/appointment_bookings",
         params: {
           appointment_booking: {
             appointment_calendar_id: calendar.id,
             contact_id: contact.id,
             starts_at: next_weekday_slot.iso8601
           }
         },
         headers: admin_headers,
         as: :json

    expect(response).to have_http_status(:success)
    booking_id = response.parsed_body['id']

    post "/api/v1/accounts/#{account.id}/appointment_bookings/#{booking_id}/cancel",
         headers: admin_headers,
         as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body['status']).to eq('cancelled')
  end
end
