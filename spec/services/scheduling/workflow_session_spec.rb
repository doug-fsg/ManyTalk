# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Scheduling::WorkflowSession do
  let(:account) { create(:account) }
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
            'data' => { 'calendar_id' => calendar.id, 'operations' => ['book'], 'duration' => 24, 'unit' => 'hours' }
          },
          { 'id' => 'action_1', 'type' => 'action', 'data' => { 'action_name' => 'add_label', 'action_params' => ['reservado'] } }
        ],
        'edges' => [
          { 'source' => 'trigger_1', 'target' => 'sched_1' },
          { 'source' => 'sched_1', 'target' => 'action_1', 'sourceHandle' => 'completed' }
        ]
      }
    )
  end
  let(:enrollment) do
    create(:workflow_enrollment, workflow: workflow, conversation: conversation, account: account, contact: contact, status: 'active')
  end

  def next_weekday_slot
    zone = calendar.zone
    date = zone.today + 2.days
    date += 1.day while date.saturday? || date.sunday?
    zone.local(date.year, date.month, date.day, 10, 0)
  end

  it 'rejects an expired slot without creating a booking' do
    enrollment.update!(status: 'waiting', current_node_id: 'sched_1')
    enrollment.set_scheduling_watch!(
      node_id: 'sched_1',
      baseline_at: 1.minute.ago,
      deadline_at: 1.day.from_now,
      step: 'pick_time',
      extra: { 'calendar_id' => calendar.id }
    )
    expired = 2.days.ago
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: '10:00',
      content_attributes: { in_reply_to_interactive_id: "sched:#{calendar.id}:#{expired.to_i}" }
    )

    described_class.new(enrollment: enrollment, message: message).handle_reply

    expect(AppointmentBooking.confirmed.count).to eq(0)
    expect(enrollment.reload.scheduling_watch_active?).to eq(true)
  end

  it 'clears scheduling_watch on jump_to_node' do
    enrollment.update!(status: 'waiting', current_node_id: 'sched_1')
    enrollment.set_scheduling_watch!(
      node_id: 'sched_1',
      baseline_at: Time.current,
      deadline_at: 1.day.from_now,
      step: 'menu',
      extra: { 'calendar_id' => calendar.id }
    )

    Workflows::EnrollmentControlService.new.jump_to_node(
      enrollment: enrollment,
      node_id: 'action_1',
      user: create(:user, account: account, role: :administrator)
    )

    expect(enrollment.reload.context['scheduling_watch']).to be_blank
  end

  def update_scheduling_data!(attrs)
    graph = workflow.graph.deep_dup
    node = graph['nodes'].find { |item| item['id'] == 'sched_1' }
    node['data'] = node['data'].merge(attrs)
    workflow.update!(graph: graph)
  end

  it 'does not send an automatic confirmation after booking' do
    enrollment.update!(status: 'waiting', current_node_id: 'sched_1')
    enrollment.set_scheduling_watch!(
      node_id: 'sched_1',
      baseline_at: 1.minute.ago,
      deadline_at: 1.day.from_now,
      step: 'pick_time',
      extra: { 'calendar_id' => calendar.id, 'selected_date' => next_weekday_slot.to_date.to_s }
    )
    slot = next_weekday_slot
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: '10:00',
      content_attributes: { in_reply_to_interactive_id: "sched:#{calendar.id}:#{slot.to_i}" }
    )

    described_class.new(enrollment: enrollment, message: message).handle_reply

    expect(AppointmentBooking.confirmed.where(contact: contact, appointment_calendar: calendar)).to be_present
    expect(conversation.messages.outgoing.map(&:content).join).not_to include('Horário confirmado')
    expect(enrollment.reload.scheduling_watch_active?).to eq(false)
    expect(enrollment.context.dig('scheduling', 'last_booking_id')).to be_present
  end

  it 'finishes list-only flows after showing bookings' do
    update_scheduling_data!('operations' => ['list'])
    enrollment.update!(status: 'waiting', current_node_id: 'sched_1')
    enrollment.set_scheduling_watch!(
      node_id: 'sched_1',
      baseline_at: 1.minute.ago,
      deadline_at: 1.day.from_now,
      step: 'menu',
      extra: { 'calendar_id' => calendar.id }
    )
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: 'Ver meus horários',
      content_attributes: { in_reply_to_interactive_id: 'sched:menu:list' }
    )

    described_class.new(enrollment: enrollment, message: message).handle_reply

    expect(enrollment.reload.scheduling_watch_active?).to eq(false)
    expect(enrollment.status).to eq('completed')
  end

  it 'does not infer menu actions from loose keywords' do
    update_scheduling_data!('operations' => %w[book cancel])
    enrollment.update!(status: 'waiting', current_node_id: 'sched_1')
    enrollment.set_scheduling_watch!(
      node_id: 'sched_1',
      baseline_at: 1.minute.ago,
      deadline_at: 1.day.from_now,
      step: 'menu',
      extra: { 'calendar_id' => calendar.id }
    )
    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: inbox,
      message_type: :incoming,
      sender: contact,
      content: 'quero cancelar o pedido',
      content_attributes: {}
    )

    described_class.new(enrollment: enrollment, message: message).handle_reply

    expect(enrollment.reload.scheduling_watch['step']).to eq('menu')
    expect(conversation.messages.outgoing.map(&:content).join).to include('Não entendi')
  end

  it 'accepts numeric menu replies on WhatsApp Web' do
    api_channel = create(:channel_api, account: account, additional_attributes: { 'source' => 'whatsapp_web' })
    conversation.update!(inbox: create(:inbox, account: account, channel: api_channel))
    update_scheduling_data!('operations' => %w[book list cancel reschedule])

    described_class.new(enrollment: enrollment).start(
      workflow: workflow,
      conversation: conversation,
      node: workflow.find_node('sched_1')
    )

    message = create(
      :message,
      conversation: conversation,
      account: account,
      inbox: conversation.inbox,
      message_type: :incoming,
      sender: contact,
      content: '1'
    )

    described_class.new(enrollment: enrollment.reload, message: message).handle_reply

    expect(enrollment.reload.scheduling_watch['step']).to eq('pick_date')
  end

  it 'sends a message when the calendar is inactive' do
    calendar.update!(status: 'inactive')
    enrollment.update!(current_node_id: 'sched_1')

    described_class.new(enrollment: enrollment).start(
      workflow: workflow,
      conversation: conversation,
      node: workflow.find_node('sched_1')
    )

    expect(conversation.messages.outgoing.map(&:content).join).to include('não está disponível')
    expect(enrollment.reload.scheduling_watch_active?).to eq(false)
    expect(enrollment.status).to eq('completed')
  end
end
