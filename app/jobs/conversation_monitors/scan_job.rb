# frozen_string_literal: true

class ConversationMonitors::ScanJob < ApplicationJob
  queue_as :low
  QUOTA_RECHECK_EVERY = 10

  def perform(scan_id)
    scan = ConversationMonitorScan.find_by(id: scan_id)
    return if scan.blank? || scan.status == 'completed'

    account = scan.account
    monitor = scan.conversation_monitor
    return fail_scan(scan, 'monitor_missing') if account.blank? || monitor.blank?
    return fail_scan(scan, 'feature_disabled') unless ConversationMonitors::Availability.enabled?(account)

    scan.update!(status: 'running')
    ids = ConversationMonitors::ScanQuery.new(
      account: account,
      monitor: monitor,
      params: {
        conversation_status: scan.conversation_status,
        max_conversations: scan.max_conversations,
        since_at: scan.since_at,
        until_at: scan.until_at
      }
    ).conversation_ids

    processed = 0
    matched = 0
    charged = 0.to_d
    quota_stale = true

    ids.each_with_index do |conversation_id, index|
      if quota_stale || (index % QUOTA_RECHECK_EVERY).zero?
        break unless quota_allows?(account)

        quota_stale = false
      end

      conversation = Conversation.find_by(id: conversation_id, account_id: account.id)
      next if conversation.blank?

      result = ConversationMonitors::Evaluator.call(
        account: account,
        conversation: conversation,
        monitors: [monitor],
        source: 'monitor'
      )
      next if result[:skipped]
      break fail_scan(scan, result[:error].to_s, processed: processed, matched: matched, charged: charged) if result[:error]

      processed += 1
      credits_now = result[:credits_charged].to_d
      charged += credits_now
      quota_stale = true if credits_now.positive?
      matched += 1 if result[:matched_ids].present?
    end

    scan.update!(
      status: 'completed',
      processed_count: processed,
      matched_count: matched,
      credits_charged: charged
    )
  rescue StandardError => e
    fail_scan(scan, e.message) if scan
    raise
  end

  private

  def quota_allows?(account)
    account.reload
    PlatformAi::QuotaGuard.allow?(account: account)
  end

  def fail_scan(scan, message, processed: nil, matched: nil, charged: nil)
    attrs = { status: 'failed', error_message: message.to_s.truncate(255) }
    attrs[:processed_count] = processed if processed
    attrs[:matched_count] = matched if matched
    attrs[:credits_charged] = charged if charged
    scan.update!(attrs)
  end
end
