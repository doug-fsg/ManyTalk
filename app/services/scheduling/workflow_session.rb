# frozen_string_literal: true

module Scheduling
  class WorkflowSession
    MENU_PREFIX = 'sched:menu:'
    DATE_PREFIX = 'sched:date:'
    SLOT_PREFIX = 'sched:'
    BOOKING_PREFIX = 'sched:booking:'
    MAX_LIST_ITEMS = 10
    MESSAGE_KEYS = %w[
      menu_title menu_footer menu_book menu_list menu_cancel menu_reschedule
      pick_date pick_time pick_cancel pick_reschedule
      no_availability no_slots_day no_bookings invalid_option
      slot_taken booking_error cancelled timeout
      calendar_unavailable
    ].freeze

    pattr_initialize [:enrollment!, :message]

    def start(workflow:, conversation:, node:)
      @workflow = workflow
      @conversation = conversation
      @node = node
      @data = node['data'] || {}
      @calendar = find_calendar
      if @calendar.blank? || !@calendar.active? || !calendar_available_for_inbox?
        send_text(copy('calendar_unavailable', 'Este tipo de horário não está disponível neste atendimento.'))
        return finish!('no_availability')
      end

      dates = AvailabilityQuery.new(calendar: @calendar).dates_with_availability
      if dates.empty? && enabled_operations == ['book']
        send_text(copy('no_availability', 'Não há horários disponíveis no momento.'))
        return finish!('no_availability')
      end

      deadline_at = timeout_deadline
      enrollment.set_scheduling_watch!(
        node_id: node['id'],
        baseline_at: Time.current,
        deadline_at: deadline_at,
        step: 'menu',
        extra: { 'calendar_id' => @calendar.id }
      )
      enrollment.update!(status: 'waiting', current_node_id: node['id'], resume_at: deadline_at)
      prompt_menu_or_dates
      deadline_at
    end

    def handle_reply
      return unless enrollment.scheduling_watch_active?
      return if message.present? && !enrollment.scheduling_reply_matches_message?(message)

      @workflow = enrollment.workflow
      @conversation = enrollment.conversation
      @node = @workflow.find_node(enrollment.scheduling_watch['node_id'])
      return if @node.blank?

      @data = @node['data'] || {}
      @calendar = find_calendar
      if @calendar.blank? || !@calendar.active? || !calendar_available_for_inbox?
        send_text(copy('calendar_unavailable', 'Este tipo de horário não está disponível neste atendimento.'))
        return finish!('no_availability')
      end

      reply_id = extract_reply_id
      step = enrollment.scheduling_watch['step']

      case step
      when 'menu' then handle_menu(reply_id)
      when 'pick_date' then handle_date(reply_id)
      when 'pick_time' then handle_time(reply_id)
      when 'pick_booking_cancel' then handle_cancel_booking(reply_id)
      when 'pick_booking_reschedule' then handle_reschedule_booking(reply_id)
      else
        prompt_menu_or_dates
      end
    end

    def timeout!
      send_text(copy('timeout', 'Não recebemos sua resposta. Quando quiser, envie uma mensagem de novo.'))
      finish!('timeout')
    end

    private

    def find_calendar
      calendar_id = (@data['calendar_id'].presence || enrollment.scheduling_watch['calendar_id']).to_i
      enrollment.account.appointment_calendars.find_by(id: calendar_id)
    end

    def calendar_available_for_inbox?
      @calendar.available_for_inbox?(@conversation.inbox_id)
    end

    def enabled_operations
      ops = Array(@data['operations']).presence || %w[book list cancel reschedule]
      ops.map(&:to_s) & %w[book list cancel reschedule]
    end

    def prompt_menu_or_dates
      if enabled_operations == ['book']
        send_dates
      else
        send_menu
      end
    end

    def send_menu
      items = []
      items << item(copy('menu_book', 'Reservar horário'), "#{MENU_PREFIX}book") if enabled_operations.include?('book')
      items << item(copy('menu_list', 'Ver meus horários'), "#{MENU_PREFIX}list") if enabled_operations.include?('list')
      items << item(copy('menu_cancel', 'Cancelar reserva'), "#{MENU_PREFIX}cancel") if enabled_operations.include?('cancel')
      items << item(copy('menu_reschedule', 'Alterar horário'), "#{MENU_PREFIX}reschedule") if enabled_operations.include?('reschedule')
      send_list(copy('menu_title', 'O que você quer fazer?'), items)
      enrollment.update_scheduling_watch!('step' => 'menu')
    end

    def handle_menu(reply_id)
      action = reply_id.to_s.delete_prefix(MENU_PREFIX)
      action = match_menu_label(reply_id) if action == reply_id.to_s
      action = nil unless enabled_operations.include?(action)

      case action
      when 'book' then send_dates
      when 'list' then send_contact_bookings
      when 'cancel' then send_bookings_for('pick_booking_cancel')
      when 'reschedule' then send_bookings_for('pick_booking_reschedule')
      else
        send_text(copy('invalid_option', 'Não entendi. Escolha uma opção da lista.'))
        send_menu
      end
    end

    def match_menu_label(reply_id)
      text = reply_id.to_s.strip.downcase
      return if text.blank?

      labels = {
        'book' => copy('menu_book', 'Reservar horário'),
        'list' => copy('menu_list', 'Ver meus horários'),
        'cancel' => copy('menu_cancel', 'Cancelar reserva'),
        'reschedule' => copy('menu_reschedule', 'Alterar horário')
      }
      labels.find { |action, label| enabled_operations.include?(action) && label.to_s.strip.downcase == text }&.first
    end

    def send_dates
      dates = AvailabilityQuery.new(calendar: @calendar).dates_with_availability
      if dates.empty?
        send_text(copy('no_availability', 'Não há horários disponíveis no momento.'))
        return finish!('no_availability')
      end

      items = dates.first(MAX_LIST_ITEMS).map do |entry|
        item(date_label(entry[:date]), "#{DATE_PREFIX}#{@calendar.id}:#{entry[:date]}")
      end
      send_list(copy('pick_date', 'Escolha o dia'), items)
      enrollment.update_scheduling_watch!('step' => 'pick_date')
    end

    def handle_date(reply_id)
      parsed = parse_date_id(reply_id)
      unless parsed
        send_text(copy('invalid_option', 'Não entendi. Escolha uma opção da lista.'))
        return send_dates
      end

      send_times_for(parsed)
    end

    def send_times_for(date)
      slots = AvailabilityQuery.new(calendar: @calendar).available_slots_on(date)
      if slots.empty?
        send_text(copy('no_slots_day', 'Não há horários neste dia. Escolha outra data.'))
        return send_dates
      end

      items = slots.first(MAX_LIST_ITEMS).map do |slot|
        time_label = slot[:starts_at].in_time_zone(@calendar.zone).strftime('%H:%M')
        remaining = slot[:remaining]
        title = remaining > 1 ? "#{time_label} (#{remaining} vagas)" : time_label
        item(title.truncate(24), "#{SLOT_PREFIX}#{@calendar.id}:#{slot[:starts_at].to_i}")
      end
      send_list(copy('pick_time', 'Escolha o horário'), items)
      enrollment.update_scheduling_watch!('step' => 'pick_time', 'selected_date' => date.to_s)
    end

    def handle_time(reply_id)
      starts_at = parse_slot_id(reply_id)
      if starts_at.blank?
        send_text(copy('invalid_option', 'Não entendi. Escolha uma opção da lista.'))
        selected = enrollment.scheduling_watch['selected_date']
        return send_times_for(Date.parse(selected)) if selected.present?

        return send_dates
      end

      booking_id = enrollment.scheduling_watch['reschedule_booking_id']
      begin
        booking = if booking_id.present?
                    existing = enrollment.account.appointment_bookings.find_by(id: booking_id)
                    BookingService.new(
                      calendar: @calendar,
                      contact: enrollment.contact,
                      booking: existing,
                      starts_at: starts_at,
                      conversation: @conversation,
                      enrollment: enrollment,
                      source_message: message
                    ).reschedule
                  else
                    BookingService.new(
                      calendar: @calendar,
                      contact: enrollment.contact,
                      starts_at: starts_at,
                      conversation: @conversation,
                      enrollment: enrollment,
                      source_message: message
                    ).create
                  end
      rescue BookingService::Error => e
        if %i[slot_full slot_unavailable].include?(e.code)
          send_text(copy('slot_taken', 'Esse horário acabou de ser preenchido. Escolha outro.'))
          selected = enrollment.scheduling_watch['selected_date']
          return send_times_for(Date.parse(selected)) if selected.present?

          return send_dates
        end
        send_text(copy('booking_error', 'Não foi possível reservar. Escolha outro horário.'))
        selected = enrollment.scheduling_watch['selected_date']
        return send_times_for(Date.parse(selected)) if selected.present?

        return send_dates
      end

      enrollment.update!(
        context: (enrollment.context || {}).merge(
          'scheduling' => {
            'last_booking_id' => booking.id,
            'last_booking_at' => booking.starts_at.iso8601,
            'calendar_name' => @calendar.name
          }
        )
      )
      finish!('completed')
    end

    def send_contact_bookings
      bookings = ContactBookingsQuery.new(
        account: enrollment.account,
        contact: enrollment.contact,
        calendar: @calendar
      ).upcoming
      if bookings.empty?
        send_text(copy('no_bookings', 'Você não tem reservas futuras.'))
      else
        lines = bookings.limit(10).map { |booking| format_booking(booking) }
        send_text(lines.join("\n"))
      end

      if enabled_operations == ['list']
        finish!('completed')
      else
        prompt_menu_or_dates
      end
    end

    def send_bookings_for(step)
      bookings = ContactBookingsQuery.new(
        account: enrollment.account,
        contact: enrollment.contact,
        calendar: @calendar
      ).upcoming.limit(MAX_LIST_ITEMS)
      if bookings.empty?
        send_text(copy('no_bookings', 'Você não tem reservas futuras.'))
        return finish_or_reprompt_without_bookings
      end

      items = bookings.map do |booking|
        item(format_booking(booking).truncate(24), "#{BOOKING_PREFIX}#{booking.id}")
      end
      title = step == 'pick_booking_cancel' ? copy('pick_cancel', 'Qual reserva deseja cancelar?') : copy('pick_reschedule', 'Qual reserva deseja alterar?')
      send_list(title, items)
      enrollment.update_scheduling_watch!('step' => step)
    end

    def finish_or_reprompt_without_bookings
      remaining = enabled_operations - %w[cancel reschedule]
      if remaining.empty?
        finish!('completed')
      else
        prompt_menu_or_dates
      end
    end

    def handle_cancel_booking(reply_id)
      booking = find_contact_booking(reply_id)
      unless booking
        send_text(copy('invalid_option', 'Não entendi. Escolha uma opção da lista.'))
        return send_bookings_for('pick_booking_cancel')
      end

      BookingService.new(calendar: booking.appointment_calendar, contact: enrollment.contact, booking: booking).cancel
      send_text(copy('cancelled', 'Reserva cancelada.'))
      finish!('completed')
    end

    def handle_reschedule_booking(reply_id)
      booking = find_contact_booking(reply_id)
      unless booking
        send_text(copy('invalid_option', 'Não entendi. Escolha uma opção da lista.'))
        return send_bookings_for('pick_booking_reschedule')
      end

      enrollment.update_scheduling_watch!('reschedule_booking_id' => booking.id)
      send_dates
    end

    def find_contact_booking(reply_id)
      id = reply_id.to_s.delete_prefix(BOOKING_PREFIX)
      return if id == reply_id.to_s

      enrollment.account.appointment_bookings.upcoming.find_by(id: id, contact_id: enrollment.contact_id)
    end

    def parse_date_id(reply_id)
      value = reply_id.to_s
      return unless value.start_with?(DATE_PREFIX)

      parts = value.split(':')
      return unless parts[0] == 'sched' && parts[1] == 'date'
      return unless parts[2].to_i == @calendar.id

      Date.parse(parts[3].to_s)
    rescue ArgumentError
      nil
    end

    def parse_slot_id(reply_id)
      value = reply_id.to_s
      return if value.start_with?(MENU_PREFIX, DATE_PREFIX, BOOKING_PREFIX)
      return unless value.start_with?(SLOT_PREFIX)

      parts = value.split(':')
      return unless parts.size == 3
      return unless parts[1].to_i == @calendar.id

      Time.zone.at(parts[2].to_i)
    end

    def extract_reply_id
      attrs = message&.content_attributes || {}
      interactive = attrs['in_reply_to_interactive_id'].presence ||
                    attrs[:in_reply_to_interactive_id].presence
      return interactive if interactive.present?

      baseline = enrollment.scheduling_watch['baseline_at']
      baseline_at = Time.zone.parse(baseline) if baseline.present?
      from_text_menu = TextMenuReply.resolve(
        conversation: @conversation,
        message: message,
        node_id: @node['id'],
        baseline_at: baseline_at
      )
      return from_text_menu if from_text_menu.present?

      message&.content.to_s
    end

    def format_booking(booking)
      local = booking.starts_at.in_time_zone(booking.appointment_calendar.zone)
      "#{local.strftime('%d/%m %H:%M')} · #{booking.appointment_calendar.name}"
    end

    def date_label(date)
      "#{weekday_label(date)} #{date.strftime('%d/%m')}".truncate(24)
    end

    def weekday_label(date)
      if I18n.exists?('date.abbr_day_names', scheduling_locale)
        names = I18n.t('date.abbr_day_names', locale: scheduling_locale)
        return names[date.wday] if names.is_a?(Array) && names[date.wday].present?
      end

      fallback_weekdays[date.wday]
    end

    def scheduling_locale
      locale = enrollment.account.locale.to_s
      I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.locale.to_s
    end

    def fallback_weekdays
      case scheduling_locale
      when 'pt_BR', 'pt' then %w[dom seg ter qua qui sex sáb]
      when 'es' then %w[dom lun mar mié jue vie sáb]
      else %w[Sun Mon Tue Wed Thu Fri Sat]
      end
    end

    def send_list(content, items)
      SendInteractiveMessage.new(
        conversation: @conversation,
        content: content,
        items: items,
        workflow: @workflow,
        node_id: @node['id'],
        menu_footer: copy('menu_footer', 'Digite o número da opção.')
      ).perform
    end

    def send_text(content)
      message = Messages::MessageBuilder.new(
        nil,
        @conversation,
        {
          content: content,
          private: false,
          content_attributes: {
            workflow_id: @workflow.id,
            workflow_node_id: @node['id']
          }
        }
      ).perform
      ContentAttributes.persist!(
        message,
        workflow_id: @workflow.id,
        workflow_node_id: @node['id']
      )
    end

    def item(title, value)
      { title: title.to_s.truncate(24), value: value }
    end

    def copy(key, fallback)
      (@data['messages'] || {})[key].presence || fallback
    end

    def timeout_deadline
      duration = (@data['duration'].presence || 24).to_i
      unit = @data['unit'].presence || 'hours'
      duration.public_send(unit).from_now
    rescue NoMethodError
      24.hours.from_now
    end

    def finish!(handle)
      node_id = enrollment.scheduling_watch['node_id'] || enrollment.current_node_id
      Workflows::JobScheduler.cancel_pending!(enrollment)
      execution = enrollment.workflow_step_executions.find_by(node_id: node_id)
      execution&.update!(status: 'completed', executed_at: Time.current)
      enrollment.clear_scheduling_watch!
      enrollment.update!(status: 'active')

      next_id = @workflow.next_node_id(node_id, source_handle: handle)
      if next_id.blank?
        Workflows::OrchestratorService.send(:complete_enrollment, enrollment)
      else
        enrollment.update!(current_node_id: next_id)
        Workflows::OrchestratorService.advance_from_node(@workflow, enrollment, @conversation, next_id)
      end
      Workflows::EnrollmentBroadcaster.updated(enrollment.reload)
    end
  end
end
