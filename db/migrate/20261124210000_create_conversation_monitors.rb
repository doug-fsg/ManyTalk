# frozen_string_literal: true

class CreateConversationMonitors < ActiveRecord::Migration[7.0]
  def change
    create_table :conversation_monitors do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.text :condition, null: false
      t.float :threshold, null: false, default: 0.6
      t.datetime :paused_at
      t.timestamps
    end

    create_table :conversation_monitor_evaluations do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :conversation_monitor, null: false,
                   foreign_key: { on_delete: :cascade },
                   index: { name: 'index_monitor_evaluations_on_monitor_id' }
      # conversations.id is serial (integer), not bigint.
      t.references :conversation, null: false, type: :integer, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: 'pending'
      t.float :score
      t.datetime :matched_at
      t.datetime :evaluated_at
      t.timestamps
    end

    add_index :conversation_monitor_evaluations,
              %i[conversation_monitor_id conversation_id],
              unique: true,
              name: 'index_monitor_evaluations_on_monitor_and_conversation'
    add_index :conversation_monitor_evaluations,
              %i[conversation_monitor_id status],
              name: 'index_monitor_evaluations_on_monitor_and_status'
  end
end
