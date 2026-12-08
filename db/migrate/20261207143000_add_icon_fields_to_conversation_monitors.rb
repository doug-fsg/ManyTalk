# frozen_string_literal: true

class AddIconFieldsToConversationMonitors < ActiveRecord::Migration[7.0]
  def change
    change_table :conversation_monitors, bulk: true do |t|
      t.string :icon
      t.string :icon_color
    end
  end
end