class AddSourceTypeToConversationMonitors < ActiveRecord::Migration[7.0]
  def change
    add_column :conversation_monitors, :source_type, :string, default: 'monitor'
    add_index :conversation_monitors, :source_type
  end
end
