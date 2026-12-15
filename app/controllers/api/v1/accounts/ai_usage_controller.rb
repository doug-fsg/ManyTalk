# frozen_string_literal: true

class Api::V1::Accounts::AiUsageController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def show
    render json: PlatformAi::Billing::UsageCache.fetch(Current.account) { usage_payload }
  end

  private

  def usage_payload
    limit = Current.account.ai_credit_limit
    used = Current.account.ai_credits_used.to_d
    remaining = limit.nil? ? nil : [limit.to_d - used, 0].max

    breakdown = usage_breakdown(used)

    {
      limit: numeric_value(limit),
      used: numeric_value(used),
      remaining: numeric_value(remaining),
      paused: !PlatformAi::QuotaGuard.allow?(account: Current.account),
      conversations: numeric_value(breakdown[:conversations]),
      monitors: numeric_value(breakdown[:monitors]),
      other: numeric_value(breakdown[:other])
    }
  end

  def usage_breakdown(used)
    grouped = Current.account.platform_ai_credit_events.group(:source).sum(:credits)
    monitors = grouped['monitor'].to_d
    conversations = grouped['attendant'].to_d
    conversations = attendant_from_runs if conversations.zero? && grouped['attendant'].blank?
    other = [used.to_d - conversations - monitors, 0].max
    { conversations: conversations, monitors: monitors, other: other }
  end

  def attendant_from_runs
    AiAttendantRun.where(account_id: Current.account.id).sum(:tokens).to_d / Workflows::PlatformAiCompletion::TOKENS_PER_CREDIT
  end

  def numeric_value(value)
    return if value.nil?

    decimal = value.to_d
    decimal == decimal.to_i ? decimal.to_i : decimal.to_f
  end
end
