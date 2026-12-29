# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflows::MessageInterpolator do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', email: 'maria@example.com') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }

  it 'interpolates contact variables' do
    result = described_class.new(conversation).interpolate('Olá {{contact.first_name}}!')
    expect(result).to eq('Olá Maria!')
  end

  it 'supports contact.phone alias and last_name' do
    contact.update!(phone_number: '+5511999999999')
    result = described_class.new(conversation).interpolate(
      '{{contact.last_name}} {{contact.phone}}'
    )
    expect(result).to eq('Silva +5511999999999')
  end

  it 'returns empty string for unknown variables' do
    result = described_class.new(conversation).interpolate('{{unknown.field}}')
    expect(result).to eq('')
  end

  it 'interpolates the last scheduling booking' do
    calendar = create(:appointment_calendar, account: account, name: 'Consulta')
    starts_at = calendar.zone.local(2026, 12, 28, 17, 30)
    booking = create(
      :appointment_booking,
      account: account,
      appointment_calendar: calendar,
      contact: contact,
      conversation: conversation,
      starts_at: starts_at,
      ends_at: starts_at + 30.minutes
    )
    workflow = create(:workflow, account: account)
    create(
      :workflow_enrollment,
      workflow: workflow,
      conversation: conversation,
      account: account,
      contact: contact,
      context: { 'scheduling' => { 'last_booking_id' => booking.id } }
    )

    result = described_class.new(conversation).interpolate(
      'Marcado para {{scheduling.date}} às {{scheduling.time}} ({{scheduling.calendar}})'
    )
    expect(result).to eq('Marcado para 28/12 às 17:30 (Consulta)')
  end
end
