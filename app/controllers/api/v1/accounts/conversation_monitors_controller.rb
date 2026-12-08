# frozen_string_literal: true

class Api::V1::Accounts::ConversationMonitorsController < Api::V1::Accounts::BaseController
  PREVIEW_COOLDOWN = 30.seconds.to_i
  PAGE_SIZE = 20
  DEFAULT_ICON = 'book-pulse'
  DEFAULT_ICON_COLOR = '#3B82F6'

  before_action :check_admin_authorization?
  before_action :ensure_feature_enabled
  before_action :set_monitor, only: %i[show update destroy conversations timeseries scan_estimate create_scan show_scan]

  rescue_from ConversationMonitors::ParametersError do |error|
    render json: { error: error.message }, status: :unprocessable_entity
  end

  def index
    page = params[:page] ? ConversationMonitors::Buckets.integer!(params[:page]) : 1
    raise ConversationMonitors::ParametersError, 'invalid_page' unless page.between?(1, 100_000)

    scope = Current.account.conversation_monitors.order(created_at: :desc, id: :desc)
    monitors = scope.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).to_a
    counts = matched_counts(monitors)
    recent = recent_matched_counts(monitors)
    render json: {
      payload: monitors.map { |monitor| serialize(monitor, matched_count: counts[monitor.id].to_i, recent_count: recent[monitor.id].to_i) },
      meta: {
        total_count: scope.count,
        page: page,
        configured: conversation_monitors_configured?,
        usage: ConversationMonitors::Usage.new(Current.account.id).snapshot
      }
    }
  end

  def show
    render json: serialize(@monitor, matched_count: @monitor.evaluations.matched.count, last_scan: @monitor.scans.order(id: :desc).first)
             .merge(usage: ConversationMonitors::Usage.new(Current.account.id).snapshot)
  end

  def create
    if Current.account.conversation_monitors.count >= ConversationMonitor::MAX_PER_ACCOUNT
      return render json: { error: 'monitor_limit' }, status: :unprocessable_entity
    end

    monitor = Current.account.conversation_monitors.create!(
      create_attributes.merge(user: Current.user)
    )
    render json: serialize(monitor, matched_count: 0), status: :created
  end

  def update
    reset_evaluations = condition_changed?
    apply_pause_state
    @monitor.update!(update_attributes)
    @monitor.evaluations.delete_all if reset_evaluations
    render json: serialize(@monitor, matched_count: @monitor.evaluations.matched.count)
  end

  def destroy
    @monitor.destroy!
    head :no_content
  end

  def timeseries
    report = ConversationMonitors::Report.new(@monitor, params)
    render json: report.timeseries.merge(
      monitor: serialize(@monitor, matched_count: @monitor.evaluations.matched.count),
      usage: ConversationMonitors::Usage.new(Current.account.id).snapshot
    )
  end

  def conversations
    if params[:bucket_start].present?
      if params[:data_revision].present? &&
         ConversationMonitors::Buckets.integer!(params[:data_revision]) != @monitor.updated_at.to_i
        return render json: { error: 'data_changed' }, status: :conflict
      end

      return render json: ConversationMonitors::Report.new(@monitor, params).conversations
    end

    evaluations = @monitor.evaluations.matched.includes(:conversation).order(matched_at: :desc).limit(50)
    render json: evaluations.map { |evaluation| serialize_evaluation(evaluation) }
  end

  def preview
    condition = preview_condition
    key = "conversation_monitors:preview_limit:#{Current.account.id}:#{Current.user.id}"
    unless Redis::Alfred.set(key, '1', nx: true, ex: PREVIEW_COOLDOWN)
      retry_after = [Redis::Alfred.ttl(key), 1].max
      response.set_header('Retry-After', retry_after.to_s)
      return render json: { error: 'preview_rate_limit', retry_after: retry_after }, status: :too_many_requests
    end

    token = SecureRandom.hex(16)
    ConversationMonitors::PreviewJob.write(
      ConversationMonitors::PreviewJob.cache_key(Current.account.id, Current.user.id, token),
      { status: 'pending', condition: condition }
    )
    ConversationMonitors::PreviewJob.perform_later(Current.account.id, Current.user.id, token, condition)
    render json: { token: token, status: 'pending', retry_after: PREVIEW_COOLDOWN }, status: :accepted
  end

  def preview_status
    key = ConversationMonitors::PreviewJob.cache_key(Current.account.id, Current.user.id, params[:token])
    result = ConversationMonitors::PreviewJob.read(key)
    return head :not_found unless result

    render json: result
  end

  def scan_estimate
    estimate = scan_query.estimate
    render json: estimate.merge(
      estimated_credits: numeric_value(estimate[:estimated_credits]),
      remaining_credits: numeric_value(estimate[:remaining_credits])
    )
  end

  def create_scan
    estimate = scan_query.estimate
    scan = @monitor.scans.create!(
      account: Current.account,
      status: 'queued',
      conversation_status: estimate[:conversation_status],
      since_at: estimate[:since_at],
      until_at: estimate[:until_at],
      max_conversations: estimate[:max_conversations],
      estimated_credits: estimate[:estimated_credits],
      eligible_count: estimate[:eligible_count]
    )
    ConversationMonitors::ScanJob.perform_later(scan.id)
    render json: serialize_scan(scan), status: :accepted
  end

  def show_scan
    render json: serialize_scan(@monitor.scans.find(params[:scan_id]))
  end

  private

  def conversation_monitors_configured?
    ConversationMonitors::Availability.enabled?(Current.account)
  end

  def ensure_feature_enabled
    return if ConversationMonitors::Availability.enabled?(Current.account)

    render json: { error: 'feature_disabled' }, status: :forbidden
  end

  def set_monitor
    @monitor = Current.account.conversation_monitors.find(params[:id])
  end

  def create_attributes
    attrs = monitor_params.to_h
    {
      name: attrs[:name].to_s.strip,
      condition: attrs[:condition].to_s.strip,
      threshold: attrs[:threshold] || ConversationMonitor::DEFAULT_THRESHOLD,
      icon: attrs[:icon].presence || DEFAULT_ICON,
      icon_color: attrs[:icon_color].presence || DEFAULT_ICON_COLOR
    }
  end

  def update_attributes
    attrs = monitor_params.to_h
    permitted = {}
    permitted[:name] = attrs[:name].to_s.strip if attrs[:name].present?
    permitted[:condition] = attrs[:condition].to_s.strip if attrs[:condition].present?
    permitted[:threshold] = attrs[:threshold] if attrs.key?(:threshold)
    permitted[:icon] = attrs[:icon] if attrs.key?(:icon)
    permitted[:icon_color] = attrs[:icon_color] if attrs.key?(:icon_color)
    permitted
  end

  def monitor_params
    params.permit(:name, :condition, :threshold, :active, :icon, :icon_color)
  end

  def preview_condition
    condition = params[:condition]
    unless condition.is_a?(String) && condition.strip.present? && condition.length <= ConversationMonitor::MAX_CONDITION_LENGTH
      raise ConversationMonitors::ParametersError, 'invalid_parameters'
    end

    condition.strip
  end

  def condition_changed?
    params[:condition].present? && params[:condition] != @monitor.condition
  end

  def apply_pause_state
    return unless params.key?(:active)

    active = ActiveModel::Type::Boolean.new.cast(params[:active])
    @monitor.paused_at = active ? nil : Time.current
  end

  def scan_query
    @scan_query ||= ConversationMonitors::ScanQuery.new(account: Current.account, monitor: @monitor, params: params)
  end

  def matched_counts(monitors)
    ConversationMonitorEvaluation.matched
                                 .where(conversation_monitor_id: monitors.map(&:id))
                                 .group(:conversation_monitor_id)
                                 .count
  end

  def recent_matched_counts(monitors)
    ConversationMonitorEvaluation.matched
                                 .where(conversation_monitor_id: monitors.map(&:id))
                                 .where('matched_at >= ?', 7.days.ago)
                                 .group(:conversation_monitor_id)
                                 .count
  end

  def serialize(monitor, matched_count:, recent_count: nil, last_scan: nil)
    {
      id: monitor.id,
      name: monitor.name,
      condition: monitor.condition,
      threshold: monitor.threshold,
      active: monitor.active?,
      paused_at: monitor.paused_at&.to_i,
      icon: monitor.icon,
      icon_color: monitor.icon_color,
      matched_count: matched_count,
      recent_count: recent_count || matched_count,
      collection_version: monitor.updated_at.to_i,
      created_at: monitor.created_at,
      processing: processing_state(monitor),
      last_scan: last_scan && serialize_scan(last_scan)
    }
  end

  def processing_state(monitor)
    pending = monitor.evaluations.where(status: 'pending').exists?
    scan_running = monitor.scans.where(status: %w[queued running]).exists?
    errors = monitor.evaluations.where(status: 'error').exists?
    state = if monitor.paused_at
              'paused'
            elsif scan_running
              'scanning'
            elsif pending
              'checking'
            else
              'live'
            end
    { state: state, errors: errors }
  end

  def serialize_evaluation(evaluation)
    conversation = evaluation.conversation
    {
      id: evaluation.id,
      score: evaluation.score,
      matched_at: evaluation.matched_at,
      conversation_id: conversation&.display_id,
      inbox_id: conversation&.inbox_id
    }
  end

  def serialize_scan(scan)
    {
      id: scan.id,
      status: scan.status,
      conversation_status: scan.conversation_status,
      since_at: scan.since_at,
      until_at: scan.until_at,
      max_conversations: scan.max_conversations,
      estimated_credits: numeric_value(scan.estimated_credits),
      eligible_count: scan.eligible_count,
      processed_count: scan.processed_count,
      matched_count: scan.matched_count,
      credits_charged: numeric_value(scan.credits_charged),
      error_message: scan.error_message
    }
  end

  def numeric_value(value)
    return if value.nil?

    decimal = value.to_d
    decimal == decimal.to_i ? decimal.to_i : decimal.to_f
  end
end