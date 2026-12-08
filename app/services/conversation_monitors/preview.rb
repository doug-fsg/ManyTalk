# frozen_string_literal: true

module ConversationMonitors
  class Preview
    SAMPLE_SIZE = 5
    LOOKBACK = 7.days

    PreviewMonitor = Struct.new(:id, :condition, keyword_init: true)

    def self.run(account_id:, condition:)
      new(account_id: account_id, condition: condition).run
    end

    def initialize(account_id:, condition:)
      @account = Account.find(account_id)
      @condition = condition
    end

    def run
      scope = @account.conversations.where('conversations.created_at >= ?', LOOKBACK.ago)
      eligible = scope.joins(:messages)
                      .where(messages: { private: false, message_type: %i[incoming outgoing] })
                      .distinct
      sampled = eligible.order(created_at: :desc).limit(SAMPLE_SIZE).to_a
      excluded = [eligible.count - sampled.size, 0].max
      monitor = PreviewMonitor.new(id: 'preview', condition: @condition)

      payload = sampled.filter_map do |conversation|
        score = evaluate(conversation, monitor)
        next if score.nil?

        matched = score >= ConversationMonitor::DEFAULT_THRESHOLD
        serialize_row(conversation, score, matched)
      end

      {
        sampled: sampled.size,
        excluded: excluded,
        payload: payload
      }
    end

    private

    def evaluate(conversation, monitor)
      return unless PlatformAi::QuotaGuard.allow?(account: @account)

      completion = Workflows::PlatformAiCompletion.complete(
        account: @account,
        messages: PromptBuilder.messages_for(conversation: conversation, monitors: [monitor]),
        source: 'monitor_preview'
      )
      return if completion[:error]

      ScoreParser.parse(completion[:content])['preview']
    end

    def serialize_row(conversation, score, matched)
      contact = conversation.contact
      {
        conversation: { id: conversation.display_id, inbox_id: conversation.inbox_id },
        contact: { id: contact&.id, name: contact&.name },
        meta: {
          score: score,
          matched: matched
        }
      }
    end
  end
end