# frozen_string_literal: true

class AddMonitorScansAndAiCreditEvents < ActiveRecord::Migration[7.0]
  def change
    create_table :platform_ai_credit_events do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :source, null: false
      t.decimal :credits, precision: 16, scale: 4, null: false
      t.integer :tokens, default: 0, null: false
      t.timestamps
    end
    add_index :platform_ai_credit_events, %i[account_id source],
              name: 'index_platform_ai_credit_events_on_account_and_source'

    create_table :conversation_monitor_scans do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :conversation_monitor, null: false,
                   foreign_key: { on_delete: :cascade },
                   index: { name: 'index_monitor_scans_on_monitor_id' }
      t.string :status, null: false, default: 'queued'
      t.string :conversation_status, null: false, default: 'resolved'
      t.datetime :since_at
      t.datetime :until_at
      t.integer :max_conversations, null: false, default: 100
      t.decimal :estimated_credits, precision: 16, scale: 4, default: 0, null: false
      t.integer :eligible_count, default: 0, null: false
      t.integer :processed_count, default: 0, null: false
      t.integer :matched_count, default: 0, null: false
      t.decimal :credits_charged, precision: 16, scale: 4, default: 0, null: false
      t.string :error_message
      t.timestamps
    end
  end
end
