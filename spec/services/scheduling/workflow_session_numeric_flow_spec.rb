# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::WorkflowSession do
  let(:account) { create(:account, locale: 'pt_BR') }
  let(:calendar) { create(:appointment_calendar, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }
  let(:workflow) do
    create(
      :workflow,
      account: account,
      active: true,
      graph: {
        'nodes' => [
          { 'id' => 'trigger_1', 'type' => 'trigger', 'data' => { 'event_name' => 'manual' } },
          {
            'id' => 'sched_1',
            'type' => 'scheduling',
            'data' => {
              'calendar_id' => calendar.id,
              'operations' => %w[book list cancel reschedule],
              'duration' => 24,
              'unit' => 'hours'
            }
          },
          {
            'id' => 'action_1',
            'type' => 'action',
            'data' => {
              'action_name' => 'send_message',
              'action_params' => ['ok, marcado! {{scheduling.date}} às {{scheduling.time}}']
            }
          }
        ],
        'edges' => [
          { 'source' => 'trigger_1', 'target' => 'sched_1' },
          { 'source' => 'sched_1', 'target' => 'action_1', 'sourceHandle' => 'completed' }
        ]
      }
    )
  end
  let(:enrollment) do
    create(
      :workflow_enrollment,
      workflow: workflow,
      conversation: conversation,
      account: account,
      contact: contact,
      status: 'active',
      current_node_id: 'sched_1'
    )
  end

  def start_scheduling!
    described_class.new(enrollment: enrollment).start(
      workflow: workflow,
      conversation: conversation,
      node: workflow.find_node('sched_1')
    )
    enrollment.reload
  end

  def reply!(content)
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: content
    )
    WorkflowEnrollment.handle_reply!(conversation, message)
    enrollment.reload
    message
  end

  def outgoing_texts
    conversation.messages.outgoing.reorder(:created_at, :id).map(&:content)
  end

  def last_outgoing
    conversation.messages.outgoing.reorder(:created_at, :id).last
  end

  def book_first_slot!
    start_scheduling!
    reply!('1')
    reply!('1')
    reply!('1')
    AppointmentBooking.confirmed.find_by(contact: contact, appointment_calendar: calendar)
  end

  def restart_scheduling!
    enrollment.update!(status: 'active', current_node_id: 'sched_1')
    start_scheduling!
  end

  around do |example|
    I18n.with_locale(:pt_BR) { example.run }
  end

  def expect_readable_menu!(content, title:)
    expect(content).to include(title)
    expect(content).to include('Digite o número da opção.')
    expect(content).not_to include('Translation missing')
    expect(content).not_to include('translation missing')
  end

  it 'sends a numbered text menu and opens date selection when the contact replies 1' do
    start_scheduling!

    expect(last_outgoing.content_type).to eq('text')
    expect(last_outgoing.content).to include('1️⃣ Reservar horário')
    expect(last_outgoing.content).to include('2️⃣ Ver meus horários')
    expect(last_outgoing.content).to include('3️⃣ Cancelar reserva')
    expect(last_outgoing.content).to include('4️⃣ Alterar horário')
    expect_readable_menu!(last_outgoing.content, title: 'O que você quer fazer?')
    expect(conversation.messages.outgoing.where(content_type: 'input_select')).to be_empty

    reply!('1')

    expect(enrollment.scheduling_watch['step']).to eq('pick_date')
    expect(outgoing_texts.join).not_to include('Não entendi')
    expect_readable_menu!(last_outgoing.content, title: 'Escolha o dia')
    expect(last_outgoing.content).to match(/1️⃣ (dom|seg|ter|qua|qui|sex|sáb) \d{2}\/\d{2}/)
    expect(last_outgoing.content).not_to match(/1️⃣ \d{2}\/\d{2}/)
  end

  it 'books the first available slot with numbered replies' do
    start_scheduling!
    reply!('1')
    expect_readable_menu!(last_outgoing.content, title: 'Escolha o dia')
    expect(last_outgoing.content).to match(/1️⃣ (dom|seg|ter|qua|qui|sex|sáb) \d{2}\/\d{2}/)

    reply!('1')
    expect(enrollment.scheduling_watch['step']).to eq('pick_time')
    expect_readable_menu!(last_outgoing.content, title: 'Escolha o horário')
    expect(last_outgoing.content).to match(/1️⃣ \d{2}:\d{2}/)

    reply!('1')
    booking = AppointmentBooking.confirmed.find_by(contact: contact, appointment_calendar: calendar)
    local = booking.starts_at.in_time_zone(calendar.zone)

    expect(booking).to be_present
    expect(outgoing_texts.join).not_to include('Horário confirmado')
    expect(last_outgoing.content).to eq("ok, marcado! #{local.strftime('%d/%m')} às #{local.strftime('%H:%M')}")
    expect(last_outgoing.content).not_to include('Translation missing')
    expect(enrollment.scheduling_watch_active?).to be(false)
  end

  it 'lists, reschedules and cancels with numbered replies' do
    booked = book_first_slot!
    restart_scheduling!

    reply!('2')
    expect(outgoing_texts.join).to include(booked.starts_at.in_time_zone(calendar.zone).strftime('%d/%m %H:%M'))
    expect(outgoing_texts.join).not_to include('Translation missing')
    expect_readable_menu!(last_outgoing.content, title: 'O que você quer fazer?')

    reply!('4')
    expect(enrollment.scheduling_watch['step']).to eq('pick_booking_reschedule')
    expect_readable_menu!(last_outgoing.content, title: 'Qual reserva deseja alterar?')
    expect(last_outgoing.content).to match(/1️⃣ \d{2}\/\d{2} \d{2}:\d{2}/)

    reply!('1')
    expect_readable_menu!(last_outgoing.content, title: 'Escolha o dia')
    expect(last_outgoing.content).to match(/1️⃣ (dom|seg|ter|qua|qui|sex|sáb) \d{2}\/\d{2}/)

    reply!('2')
    expect_readable_menu!(last_outgoing.content, title: 'Escolha o horário')
    expect(last_outgoing.content).to match(/1️⃣ \d{2}:\d{2}/)

    reply!('1')
    rescheduled = AppointmentBooking.confirmed.find_by(contact: contact, appointment_calendar: calendar)
    expect(rescheduled.starts_at).not_to eq(booked.starts_at)
    expect(outgoing_texts.join).not_to include('Horário confirmado')

    restart_scheduling!
    reply!('3')
    expect(enrollment.scheduling_watch['step']).to eq('pick_booking_cancel')
    expect_readable_menu!(last_outgoing.content, title: 'Qual reserva deseja cancelar?')
    reply!('1')

    expect(outgoing_texts.join).to include('Reserva cancelada.')
    expect(AppointmentBooking.confirmed.where(contact: contact, appointment_calendar: calendar)).to be_empty
  end

  it 'accepts a numeric reply even when the menu was stored without scheduling flags' do
    start_scheduling!
    menu = last_outgoing
    menu.update!(
      content_attributes: {
        items: menu.content_attributes['items'] || menu.content_attributes[:items]
      }
    )

    reply!('1')

    expect(enrollment.scheduling_watch['step']).to eq('pick_date')
    expect(outgoing_texts.join).not_to include('Não entendi')
  end
end
