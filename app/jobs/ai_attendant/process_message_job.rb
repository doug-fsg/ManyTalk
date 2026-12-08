# frozen_string_literal: true

class AiAttendant::ProcessMessageJob < ApplicationJob
  queue_as :high

  LLM_FALLBACK_TEXT = AiAttendant::CustomerNotice::RETRY

  def perform(account_id, inbox_id, conversation_id, message_ids = [])
    account = Account.find_by(id: account_id)
    inbox = Inbox.find_by(id: inbox_id)
    conversation = Conversation.find_by(id: conversation_id)
    return if account.blank? || inbox.blank? || conversation.blank?

    combined_content = take_combined_content(
      account_id: account.id,
      inbox_id: inbox.id,
      conversation_id: conversation.id,
      message_ids: message_ids
    )
    return unless account.feature_enabled?(AiAttendant::Eligibility::FEATURE_NAME)

    config = AiAttendantConfig.for_inbox(inbox.id).find_by(account_id: account.id)
    return persist_run(account: account, conversation: conversation, inbox: inbox, status: 'skipped', skip_reason: 'config_missing') if config.blank?

    unless AiAttendant::WorkingHoursPolicy.allow?(inbox: inbox, schedule_mode: config.schedule_mode)
      handle_outside_schedule(account: account, conversation: conversation, inbox: inbox, config: config)
      return
    end

    unless PlatformAi::QuotaGuard.allow?(account: account)
      AiAttendant::HandoffService.new(
        conversation: conversation,
        summary: AiAttendant::CustomerNotice::NO_CREDITS,
        config: config,
        customer_notice: AiAttendant::CustomerNotice::NO_CREDITS
      ).perform
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'handoff',
        skip_reason: 'no_credits'
      )
    end

    combined_content = with_audio_transcripts(combined_content, message_ids, account)
    if combined_content.blank?
      if audio_in?(message_ids)
        notice_message = latest_message(message_ids)
        AiAttendant::CustomerNotice.deliver!(message: notice_message, reason: 'audio_unsupported') if notice_message
        return persist_run(
          account: account,
          conversation: conversation,
          inbox: inbox,
          status: 'skipped',
          skip_reason: 'transcription_failed'
        )
      end

      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'skipped',
        skip_reason: 'empty_content'
      )
    end

    decision = AiAttendant::HandoffGuard.evaluate(text: combined_content, config: config)
    if decision.forced?
      AiAttendant::HandoffService.new(
        conversation: conversation,
        summary: decision.summary,
        config: config
      ).perform
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'handoff',
        skip_reason: decision.reason
      )
    end

    memory = AiAttendant::ConversationMemory.build(conversation: conversation, exclude_ids: message_ids)
    system = AiAttendant::PromptBuilder.build_system(config: config, conversation: conversation)
    system = "#{system}\n\nMemória da conversa\n#{memory.summary}" if memory.summary.present?
    user = AiAttendant::PromptBuilder.build_user(config: config, combined_text: combined_content, at: Time.current)
    history = memory.history

    result = AiAttendant::ChatService.new(
      conversation: conversation,
      config: config,
      system: system,
      user: user,
      history: history
    ).perform

    handle_chat_result(account: account, conversation: conversation, inbox: inbox, config: config, result: result)
  end

  private

  def take_combined_content(account_id:, inbox_id:, conversation_id:, message_ids:)
    buffer = AiAttendant::MessageBuffer.new(
      account_id: account_id,
      inbox_id: inbox_id,
      conversation_id: conversation_id
    )
    content = buffer.combined_content.presence || content_from_message_ids(message_ids)
    buffer.clear!
    content.to_s
  end

  def content_from_message_ids(message_ids)
    Message.where(id: Array(message_ids)).order(:created_at).filter_map { |message| message.content.presence }.join("\n")
  end

  def with_audio_transcripts(text, message_ids, _account)
    parts = [text.presence]
    Message.where(id: Array(message_ids)).includes(:attachments).find_each do |message|
      next unless message.attachments.any?(&:audio?)

      result = AiAttendant::AudioTranscriber.call(message: message)
      parts << "[Áudio transcrito] #{result.text}" if result&.text.present?
    end
    parts.compact.join("\n")
  end

  def audio_in?(message_ids)
    Message.where(id: Array(message_ids)).any? { |message| message.attachments.any?(&:audio?) }
  end

  def latest_message(message_ids)
    Message.where(id: Array(message_ids)).order(:created_at).last
  end

  def handle_chat_result(account:, conversation:, inbox:, config:, result:)
    payload = (result || {}).with_indifferent_access
    text = payload[:text].presence
    handed_off = ActiveModel::Type::Boolean.new.cast(payload[:handoff])
    tokens = payload[:tokens].to_i
    metadata = { 'credits_charged' => payload[:credits_charged] }.compact

    if text.present? && !handed_off && AiAttendant::HandoffGuard.claimed_transfer?(text)
      AiAttendant::HandoffService.new(
        conversation: conversation,
        summary: AiAttendant::HandoffGuard::CLAIMED_TRANSFER_SUMMARY,
        config: config
      ).perform
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'handoff',
        skip_reason: 'claimed_transfer',
        tokens: tokens,
        metadata: metadata
      )
    end

    if text.present?
      AiAttendant::ResponseSender.new(
        conversation: conversation,
        sender: config.message_sender,
        text: text,
        config: config
      ).perform
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: handed_off ? 'handoff' : 'success',
        tokens: tokens,
        metadata: metadata
      )
    end

    if handed_off
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'handoff',
        tokens: tokens,
        metadata: metadata
      )
    end

    AiAttendant::ResponseSender.new(
      conversation: conversation,
      sender: config.message_sender,
      text: LLM_FALLBACK_TEXT,
      config: config
    ).perform
    persist_run(
      account: account,
      conversation: conversation,
      inbox: inbox,
      status: 'error',
      tokens: tokens,
      error_message: LLM_FALLBACK_TEXT,
      metadata: metadata
    )
  end

  def handle_outside_schedule(account:, conversation:, inbox:, config:)
    if config.schedule_mode == 'outside_inbox_hours'
      AiAttendant::HandoffService.new(
        conversation: conversation,
        summary: AiAttendant::CustomerNotice::OFFICE_HOURS,
        config: config,
        customer_notice: AiAttendant::CustomerNotice::OFFICE_HOURS
      ).perform
      return persist_run(
        account: account,
        conversation: conversation,
        inbox: inbox,
        status: 'handoff',
        skip_reason: 'working_hours'
      )
    end

    text = inbox.out_of_office_message.presence || AiAttendant::CustomerNotice::CLOSED
    AiAttendant::ResponseSender.new(
      conversation: conversation,
      sender: config.message_sender,
      text: text,
      config: config
    ).perform
    persist_run(
      account: account,
      conversation: conversation,
      inbox: inbox,
      status: 'skipped',
      skip_reason: 'working_hours'
    )
  end

  def persist_run(account:, conversation:, inbox:, status:, skip_reason: nil, tokens: 0, error_message: nil, metadata: {})
    AiAttendantRun.create!(
      account: account,
      conversation: conversation,
      inbox: inbox,
      status: status,
      skip_reason: skip_reason,
      tokens: tokens,
      error_message: error_message,
      metadata: metadata
    )
  end
end
