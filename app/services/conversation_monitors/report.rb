# frozen_string_literal: true

module ConversationMonitors
  class Report
    PER_PAGE = 25

    def initialize(monitor, params)
      @monitor = monitor
      @collection_ends_at = monitor.paused_at || Time.current
      @params = params
      timezone = monitor.account.custom_attributes&.dig('timezone') || monitor.account.try(:reporting_timezone)
      default_timezone = timezone.present? ? ActiveSupport::TimeZone[timezone].tzinfo.name : 'UTC'
      @buckets = Buckets.new(params, default_timezone: default_timezone)
    end

    def timeseries
      counts = bucket_counts(matched_scope)
      {
        time_basis: 'conversation_created_at',
        timezone: @buckets.timezone,
        interval: @buckets.interval,
        data_revision: @monitor.updated_at.to_i,
        total_count: counts.values.sum,
        buckets: @buckets.ranges.each_with_index.map do |range, index|
          {
            start: range.begin.to_i,
            end: range.end.to_i,
            count: counts.fetch(index, 0),
            covered: range.end <= @collection_ends_at
          }
        end
      }
    end

    def conversations
      range = @buckets.range_at(@params[:bucket_start])
      page = current_page
      scope = matched_in_range(range)
      total = scope.count
      records = scope.includes(:contact, :inbox, :assignee)
                     .order(created_at: :desc, id: :desc)
                     .offset((page - 1) * PER_PAGE)
                     .limit(PER_PAGE)
      {
        meta: {
          record_type: 'conversation',
          total_count: total,
          conversation_count: total,
          current_page: page,
          per_page: PER_PAGE,
          data_revision: @monitor.updated_at.to_i,
          bucket: { since: range.begin.to_i, until: range.end.to_i }
        },
        payload: records.map { |record| serialize_conversation(record) }
      }
    end

    private

    def matched_scope
      conversation_ids = @monitor.evaluations.matched.select(:conversation_id)
      @monitor.account.conversations.where(id: conversation_ids)
              .where(created_at: @buckets.since...@buckets.until_time)
              .select(:created_at)
    end

    def matched_in_range(range)
      conversation_ids = @monitor.evaluations.matched.select(:conversation_id)
      @monitor.account.conversations.where(id: conversation_ids, created_at: range)
    end

    def current_page
      page = @params[:page] ? Buckets.integer!(@params[:page]) : 1
      raise ParametersError, 'invalid_page' unless page.between?(1, 100_000)

      page
    end

    def bucket_counts(scope)
      boundaries = @buckets.ranges.map { |range| range.begin.to_i }.join(',')
      return {} if boundaries.blank?

      sql = <<~SQL.squish
        SELECT width_bucket(EXTRACT(EPOCH FROM matching.created_at)::double precision,
                            ARRAY[#{boundaries}]::double precision[]) - 1 AS position,
               COUNT(*) AS count
        FROM (#{scope.to_sql}) AS matching
        GROUP BY position
      SQL
      ApplicationRecord.connection.select_all(sql).to_h { |row| [row['position'].to_i, row['count'].to_i] }
    end

    def serialize_conversation(conversation)
      contact = conversation.contact
      {
        conversation: {
          id: conversation.display_id,
          inbox_id: conversation.inbox_id
        },
        contact: {
          id: contact&.id,
          name: contact&.name
        },
        assignee: {
          id: conversation.assignee_id,
          name: conversation.assignee&.name
        },
        inbox: {
          id: conversation.inbox_id,
          name: conversation.inbox&.name
        }
      }
    end
  end
end