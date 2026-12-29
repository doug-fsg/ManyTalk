# frozen_string_literal: true

class Api::V1::Accounts::AppointmentBookingsController < Api::V1::Accounts::BaseController
  RESULTS_PER_PAGE = 25
  MAX_RANGE_RESULTS = 500

  before_action :check_authorization, only: [:index, :create]
  before_action :fetch_booking, only: [:show, :cancel, :reschedule]

  def index
    @bookings = policy_scope(Current.account.appointment_bookings)
                .includes(:contact, :appointment_calendar, :conversation)
                .order(:starts_at)
    @bookings = apply_filters(@bookings)
    @bookings_count = @bookings.count
    @bookings = if date_range_filter?
                  @bookings.limit(MAX_RANGE_RESULTS)
                else
                  @bookings.page(current_page).per(RESULTS_PER_PAGE)
                end
  end

  def show; end

  def create
    calendar = policy_scope(Current.account.appointment_calendars).find(booking_params[:appointment_calendar_id])
    authorize calendar, :show?
    contact = Current.account.contacts.find(booking_params[:contact_id])
    conversation = booking_params[:conversation_id].present? ? Current.account.conversations.find(booking_params[:conversation_id]) : nil

    @booking = Scheduling::BookingService.new(
      calendar: calendar,
      contact: contact,
      starts_at: booking_params[:starts_at],
      conversation: conversation
    ).create
  rescue Scheduling::BookingService::Error => e
    render json: { error: e.code, message: I18n.t("appointments.errors.#{e.code}", default: e.message) },
           status: :unprocessable_entity
  end

  def cancel
    authorize @booking, :cancel?
    @booking = Scheduling::BookingService.new(
      calendar: @booking.appointment_calendar,
      contact: @booking.contact,
      booking: @booking
    ).cancel
  rescue Scheduling::BookingService::Error => e
    render json: { error: e.code, message: e.message }, status: :unprocessable_entity
  end

  def reschedule
    authorize @booking, :reschedule?
    @booking = Scheduling::BookingService.new(
      calendar: @booking.appointment_calendar,
      contact: @booking.contact,
      booking: @booking,
      starts_at: params[:starts_at]
    ).reschedule
  rescue Scheduling::BookingService::Error => e
    render json: { error: e.code, message: I18n.t("appointments.errors.#{e.code}", default: e.message) },
           status: :unprocessable_entity
  end

  private

  def fetch_booking
    @booking = policy_scope(Current.account.appointment_bookings).find(params[:id])
    authorize @booking
  end

  def booking_params
    params.require(:appointment_booking).permit(:appointment_calendar_id, :contact_id, :conversation_id, :starts_at)
  end

  def apply_filters(relation)
    relation = relation.where(appointment_calendar_id: params[:calendar_id]) if params[:calendar_id].present?
    relation = relation.where(contact_id: params[:contact_id]) if params[:contact_id].present?
    relation = relation.where(status: params[:status]) if params[:status].present?
    if params[:starts_from].present?
      relation = relation.where('starts_at >= ?', Time.zone.parse(params[:starts_from]))
    end
    if params[:starts_to].present?
      relation = relation.where('starts_at <= ?', Time.zone.parse(params[:starts_to]))
    end
    relation
  end

  def date_range_filter?
    params[:starts_from].present? && params[:starts_to].present?
  end

  def current_page
    params[:page].presence || 1
  end
end
