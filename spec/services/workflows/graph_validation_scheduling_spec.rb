# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflows::GraphValidationService do
  let(:account) { create(:account) }
  let(:calendar) { create(:appointment_calendar, account: account) }

  it 'accepts a scheduling node with completed handle' do
    graph = {
      'nodes' => [
        { 'id' => 'trigger_1', 'type' => 'trigger', 'data' => { 'event_name' => 'manual' } },
        { 'id' => 'sched_1', 'type' => 'scheduling', 'data' => { 'calendar_id' => calendar.id } },
        { 'id' => 'action_1', 'type' => 'action', 'data' => { 'action_name' => 'add_label', 'action_params' => ['ok'] } }
      ],
      'edges' => [
        { 'source' => 'trigger_1', 'target' => 'sched_1' },
        { 'source' => 'sched_1', 'target' => 'action_1', 'sourceHandle' => 'completed' }
      ]
    }

    result = described_class.new(graph: graph, account: account).perform
    expect(result[:valid]).to eq(true)
  end

  it 'rejects a scheduling node without calendar' do
    graph = {
      'nodes' => [
        { 'id' => 'trigger_1', 'type' => 'trigger', 'data' => { 'event_name' => 'manual' } },
        { 'id' => 'sched_1', 'type' => 'scheduling', 'data' => {} }
      ],
      'edges' => [
        { 'source' => 'trigger_1', 'target' => 'sched_1' }
      ]
    }

    result = described_class.new(graph: graph, account: account).perform
    expect(result[:valid]).to eq(false)
  end

  it 'rejects an inactive calendar' do
    calendar.update!(status: 'inactive')
    graph = {
      'nodes' => [
        { 'id' => 'trigger_1', 'type' => 'trigger', 'data' => { 'event_name' => 'manual' } },
        { 'id' => 'sched_1', 'type' => 'scheduling', 'data' => { 'calendar_id' => calendar.id } },
        { 'id' => 'action_1', 'type' => 'action', 'data' => { 'action_name' => 'add_label', 'action_params' => ['ok'] } }
      ],
      'edges' => [
        { 'source' => 'trigger_1', 'target' => 'sched_1' },
        { 'source' => 'sched_1', 'target' => 'action_1', 'sourceHandle' => 'completed' }
      ]
    }

    result = described_class.new(graph: graph, account: account).perform
    expect(result[:valid]).to eq(false)
  end
end
