# frozen_string_literal: true

module Workflows
  class MessageInterpolator
    VARIABLE_PATTERN = /\{\{([a-z_][a-z0-9_.]*)\}\}/i.freeze

    def initialize(conversation)
      @conversation = conversation
      @contact = conversation.contact
      @account = conversation.account
    end

    def interpolate(template)
      interpolate_with(template, escape: true)
    end

    def interpolate_plain(template)
      interpolate_with(template, escape: false)
    end

    def self.available_variables
      %w[
        contact.name
        contact.first_name
        contact.last_name
        contact.email
        contact.phone
        contact.phone_number
        agent.name
        agent.first_name
        agent.last_name
        agent.email
        conversation.id
        scheduling.date
        scheduling.time
        scheduling.datetime
        scheduling.calendar
      ]
    end

    private

    def interpolate_with(template, escape:)
      return template if template.blank?

      template.gsub(VARIABLE_PATTERN) do
        key = Regexp.last_match(1)
        value = resolve(key).to_s
        escape ? ERB::Util.html_escape(value) : value
      end
    end

    def resolve(key)
      case key
      when 'contact.name' then @contact&.name
      when 'contact.first_name' then first_name(@contact&.name)
      when 'contact.last_name' then last_name(@contact&.name)
      when 'contact.email' then @contact&.email
      when 'contact.phone', 'contact.phone_number' then @contact&.phone_number
      when 'agent.name' then @conversation.assignee&.name
      when 'agent.first_name' then first_name(@conversation.assignee&.name)
      when 'agent.last_name' then last_name(@conversation.assignee&.name)
      when 'agent.email' then @conversation.assignee&.email
      when 'conversation.id' then @conversation.display_id
      when 'scheduling.date' then scheduling_local&.strftime('%d/%m')
      when 'scheduling.time' then scheduling_local&.strftime('%H:%M')
      when 'scheduling.datetime' then scheduling_local&.strftime('%d/%m %H:%M')
      when 'scheduling.calendar' then last_booking&.appointment_calendar&.name
      else
        resolve_custom(key)
      end
    end

    def last_booking
      return @last_booking if defined?(@last_booking)

      booking_id = scheduling_payload['last_booking_id']
      @last_booking = booking_id.present? ? @account.appointment_bookings.find_by(id: booking_id) : nil
    end

    def scheduling_payload
      enrollment = WorkflowEnrollment.where(conversation_id: @conversation.id).order(updated_at: :desc).first
      (enrollment&.context || {})['scheduling'] || {}
    end

    def scheduling_local
      booking = last_booking
      return if booking.blank?

      booking.starts_at.in_time_zone(booking.appointment_calendar.zone)
    end

    def first_name(name)
      name.to_s.split.first
    end

    def last_name(name)
      parts = name.to_s.split
      parts.length > 1 ? parts[1..].join(' ') : ''
    end

    def resolve_custom(key)
      return nil unless key.start_with?('custom.')

      attr_key = key.delete_prefix('custom.')
      (@contact&.custom_attributes || {})[attr_key]
    end
  end
end
