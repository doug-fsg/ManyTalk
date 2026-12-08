# frozen_string_literal: true

module ConversationMonitors
  class Evaluator
    def self.call(account:, conversation:, monitors:, source: 'monitor')
      new(account: account, conversation: conversation, monitors: monitors, source: source).call
    end

    def initialize(account:, conversation:, monitors:, source:)
      @account = account
      @conversation = conversation
      @monitors = Array(monitors)
      @source = source
    end

    def call
      pending = pending_monitors
      return { skipped: true } if pending.empty?
      return { error: :quota_exceeded } unless PlatformAi::QuotaGuard.allow?(account: @account)

      completion = Workflows::PlatformAiCompletion.complete(
        account: @account,
        messages: PromptBuilder.messages_for(conversation: @conversation, monitors: pending),
        source: @source
      )
      return { error: completion[:error] } if completion[:error]

      scores = ScoreParser.parse(completion[:content])
      matched_ids = persist_scores(pending, scores)
      {
        credits_charged: completion[:credits_charged].to_d,
        matched_ids: matched_ids
      }
    end

    private

    def pending_monitors
      return [] if @monitors.empty?

      matched_ids = ConversationMonitorEvaluation.matched
                                                 .where(conversation_id: @conversation.id, conversation_monitor_id: @monitors.map(&:id))
                                                 .pluck(:conversation_monitor_id)
      @monitors.reject { |monitor| matched_ids.include?(monitor.id) }
    end

    def persist_scores(monitors, scores)
      matched_ids = []
      monitors.each do |monitor|
        score = scores[monitor.id.to_s]
        next if score.nil?

        newly_matched = write_score(monitor, score)
        next unless newly_matched

        matched_ids << monitor.id
        dispatch_monitor_matched(monitor)
      end
      matched_ids
    end

    def matched?(monitor, score)
      score.present? && score >= monitor.threshold
    end

    def write_score(monitor, score)
      evaluation = monitor.evaluations.find_or_initialize_by(conversation_id: @conversation.id)
      return false if evaluation.status == 'matched'

      matched = matched?(monitor, score)
      evaluation.assign_attributes(
        account_id: @account.id,
        status: matched ? 'matched' : 'unmatched',
        score: score,
        matched_at: matched ? Time.current : nil,
        evaluated_at: Time.current
      )
      evaluation.save!
      matched
    rescue ActiveRecord::RecordNotUnique
      false
    end

    def dispatch_monitor_matched(monitor)
      Rails.configuration.dispatcher.dispatch(
        Events::Types::MONITOR_MATCHED,
        Time.zone.now,
        conversation: @conversation,
        monitor: monitor,
        changed_attributes: { 'monitor_id' => [nil, monitor.id] }
      )
    end
  end
end
