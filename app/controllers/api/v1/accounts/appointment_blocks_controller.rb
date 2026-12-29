# frozen_string_literal: true

class Api::V1::Accounts::AppointmentBlocksController < Api::V1::Accounts::BaseController
  before_action :fetch_calendar
  before_action :fetch_block, only: [:destroy]

  def index
    authorize @calendar, :show?
    @blocks = @calendar.appointment_blocks.order(:starts_at)
  end

  def create
    authorize AppointmentBlock.new(appointment_calendar: @calendar)
    @block = @calendar.appointment_blocks.create!(block_params)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages }, status: :unprocessable_entity
  end

  def destroy
    authorize @block
    @block.destroy!
    head :ok
  end

  private

  def fetch_calendar
    @calendar = policy_scope(Current.account.appointment_calendars).find(params[:appointment_calendar_id])
  end

  def fetch_block
    @block = @calendar.appointment_blocks.find(params[:id])
  end

  def block_params
    params.require(:appointment_block).permit(:starts_at, :ends_at, :reason)
  end
end
