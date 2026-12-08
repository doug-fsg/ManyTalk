# frozen_string_literal: true

class AddResumeWhenCreditsReturnToAiAttendantConfigs < ActiveRecord::Migration[7.0]
  def change
    add_column :ai_attendant_configs, :resume_when_credits_return, :boolean, null: false, default: true
  end
end
