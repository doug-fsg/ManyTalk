# frozen_string_literal: true

class Api::V1::Accounts::AppointmentCalendarsController < Api::V1::Accounts::BaseController
  before_action :check_authorization, only: [:index, :create]
  before_action :fetch_calendar, only: [:show, :update, :destroy, :availability]

  def index
    @calendars = policy_scope(Current.account.appointment_calendars)
                 .includes(:appointment_calendar_hours, :appointment_calendar_inboxes, :appointment_calendar_members)
                 .order(:name)
  end

  def show; end

  def create
    @calendar = Current.account.appointment_calendars.new(calendar_params.except(:hours, :inbox_ids, :member_ids))
    AppointmentCalendar.transaction do
      @calendar.save!
      replace_hours!
      replace_inboxes!
      replace_members!
      ensure_default_hours!
    end
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages }, status: :unprocessable_entity
  end

  def update
    AppointmentCalendar.transaction do
      @calendar.update!(calendar_params.except(:hours, :inbox_ids, :member_ids))
      replace_hours! if calendar_params.key?(:hours)
      replace_inboxes! if calendar_params.key?(:inbox_ids)
      replace_members! if calendar_params.key?(:member_ids)
    end
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages }, status: :unprocessable_entity
  end

  def destroy
    if @calendar.future_confirmed_bookings?
      render json: { error: I18n.t('appointments.errors.future_bookings') }, status: :unprocessable_entity
      return
    end

    @calendar.update!(status: 'inactive')
    head :ok
  end

  def availability
    date = params[:date].present? ? Date.parse(params[:date]) : nil
    query = Scheduling::AvailabilityQuery.new(calendar: @calendar)
    if date
      render json: { payload: query.available_slots_on(date).map { |slot| serialize_slot(slot) } }
    else
      render json: { payload: query.dates_with_availability }
    end
  rescue ArgumentError
    render json: { error: I18n.t('appointments.errors.invalid_date') }, status: :unprocessable_entity
  end

  private

  def fetch_calendar
    @calendar = policy_scope(Current.account.appointment_calendars).find(params[:id])
    authorize @calendar
  end

  def calendar_params
    params.require(:appointment_calendar).permit(
      :name, :timezone, :status, :visibility,
      settings: {},
      hours: [:day_of_week, :closed_all_day, :open_all_day, :open_hour, :open_minutes, :close_hour, :close_minutes],
      inbox_ids: [],
      member_ids: []
    )
  end

  def replace_hours!
    hours = Array(calendar_params[:hours])
    return if hours.blank? && @calendar.appointment_calendar_hours.exists?

    @calendar.appointment_calendar_hours.destroy_all
    hours.each do |hour|
      @calendar.appointment_calendar_hours.create!(hour.to_h.merge(account_id: Current.account.id))
    end
  end

  def replace_inboxes!
    ids = Array(calendar_params[:inbox_ids]).map(&:to_i).uniq
    @calendar.appointment_calendar_inboxes.destroy_all
    ids.each do |inbox_id|
      inbox = Current.account.inboxes.find_by(id: inbox_id)
      @calendar.appointment_calendar_inboxes.create!(inbox: inbox) if inbox
    end
  end

  def replace_members!
    ids = Array(calendar_params[:member_ids]).map(&:to_i).uniq
    @calendar.appointment_calendar_members.destroy_all
    ids.each do |user_id|
      user = Current.account.users.find_by(id: user_id)
      @calendar.appointment_calendar_members.create!(user: user) if user
    end
  end

  def ensure_default_hours!
    return if @calendar.appointment_calendar_hours.exists?

    (0..6).each do |day|
      weekday = day.between?(1, 5)
      @calendar.appointment_calendar_hours.create!(
        account_id: Current.account.id,
        day_of_week: day,
        closed_all_day: !weekday,
        open_hour: weekday ? 9 : nil,
        open_minutes: weekday ? 0 : nil,
        close_hour: weekday ? 18 : nil,
        close_minutes: weekday ? 0 : nil
      )
    end
  end

  def serialize_slot(slot)
    {
      starts_at: slot[:starts_at].iso8601,
      remaining: slot[:remaining]
    }
  end
end
