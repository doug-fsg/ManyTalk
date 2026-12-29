# frozen_string_literal: true

module WorkflowEnrollment::SchedulingWatch
  extend ActiveSupport::Concern

  def scheduling_watch_active?
    return false unless waiting?

    watch = (context || {})['scheduling_watch']
    watch.present? && watch['node_id'].present?
  end

  def scheduling_watch
    (context || {})['scheduling_watch'] || {}
  end

  def set_scheduling_watch!(node_id:, baseline_at:, deadline_at:, step: 'menu', extra: {})
    payload = {
      'node_id' => node_id,
      'baseline_at' => baseline_at.iso8601(6),
      'deadline_at' => deadline_at.iso8601(6),
      'step' => step
    }.merge(extra.stringify_keys)

    update!(
      context: (context || {}).except('reply_watch', 'intent_watch').merge('scheduling_watch' => payload)
    )
  end

  def update_scheduling_watch!(attrs)
    watch = scheduling_watch.merge(attrs.stringify_keys)
    update!(context: (context || {}).merge('scheduling_watch' => watch))
  end

  def clear_scheduling_watch!
    return unless (context || {}).key?('scheduling_watch')

    update!(context: (context || {}).except('scheduling_watch'))
  end

  def scheduling_reply_matches_message?(message)
    return false if message.blank? || message.activity? || message.private?
    return false if (message.content_attributes || {})['workflow_id'].present?

    message.incoming? && message.sender_type == 'Contact'
  end
end
