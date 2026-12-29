# frozen_string_literal: true

class CreateAppointmentScheduling < ActiveRecord::Migration[7.0]
  def up
    create_appointment_calendars
    create_appointment_calendar_hours
    create_appointment_calendar_inboxes
    create_appointment_calendar_members
    create_appointment_blocks
    create_appointment_bookings
  end

  def down
    drop_table :appointment_bookings if table_exists?(:appointment_bookings)
    drop_table :appointment_blocks if table_exists?(:appointment_blocks)
    drop_table :appointment_calendar_members if table_exists?(:appointment_calendar_members)
    drop_table :appointment_calendar_inboxes if table_exists?(:appointment_calendar_inboxes)
    drop_table :appointment_calendar_hours if table_exists?(:appointment_calendar_hours)
    drop_table :appointment_calendars if table_exists?(:appointment_calendars)
  end

  private

  def create_appointment_calendars
    unless table_exists?(:appointment_calendars)
      create_table :appointment_calendars do |t|
        t.references :account, null: false, foreign_key: true
        t.string :name, null: false
        t.string :timezone, null: false, default: 'America/Sao_Paulo'
        t.string :status, null: false, default: 'active'
        t.string :visibility, null: false, default: 'account'
        t.jsonb :settings, null: false, default: {}
        t.timestamps
      end
    end

    add_index :appointment_calendars, [:account_id, :status] unless index_exists?(:appointment_calendars, [:account_id, :status])
    add_index :appointment_calendars, [:account_id, :name] unless index_exists?(:appointment_calendars, [:account_id, :name])
  end

  def create_appointment_calendar_hours
    unless table_exists?(:appointment_calendar_hours)
      create_table :appointment_calendar_hours do |t|
        t.references :appointment_calendar, null: false, foreign_key: true, index: { name: 'idx_appt_cal_hours_on_calendar_id' }
        t.references :account, null: false, foreign_key: true
        t.integer :day_of_week, null: false
        t.boolean :closed_all_day, default: false, null: false
        t.boolean :open_all_day, default: false, null: false
        t.integer :open_hour
        t.integer :open_minutes
        t.integer :close_hour
        t.integer :close_minutes
        t.timestamps
      end
    end

    unless index_exists?(:appointment_calendar_hours, [:appointment_calendar_id, :day_of_week], name: 'idx_appt_cal_hours_on_calendar_and_dow')
      add_index :appointment_calendar_hours, [:appointment_calendar_id, :day_of_week],
                unique: true, name: 'idx_appt_cal_hours_on_calendar_and_dow'
    end
  end

  def create_appointment_calendar_inboxes
    unless table_exists?(:appointment_calendar_inboxes)
      create_table :appointment_calendar_inboxes do |t|
        t.references :appointment_calendar, null: false, foreign_key: true, index: { name: 'idx_appt_cal_inboxes_on_calendar_id' }
        t.references :inbox, null: false, foreign_key: true
        t.timestamps
      end
    end

    unless index_exists?(:appointment_calendar_inboxes, [:appointment_calendar_id, :inbox_id], name: 'idx_appt_cal_inboxes_unique')
      add_index :appointment_calendar_inboxes, [:appointment_calendar_id, :inbox_id],
                unique: true, name: 'idx_appt_cal_inboxes_unique'
    end
  end

  def create_appointment_calendar_members
    unless table_exists?(:appointment_calendar_members)
      create_table :appointment_calendar_members do |t|
        t.references :appointment_calendar, null: false, foreign_key: true, index: { name: 'idx_appt_cal_members_on_calendar_id' }
        t.references :user, null: false, foreign_key: true
        t.timestamps
      end
    end

    unless index_exists?(:appointment_calendar_members, [:appointment_calendar_id, :user_id], name: 'idx_appt_cal_members_unique')
      add_index :appointment_calendar_members, [:appointment_calendar_id, :user_id],
                unique: true, name: 'idx_appt_cal_members_unique'
    end
  end

  def create_appointment_blocks
    unless table_exists?(:appointment_blocks)
      create_table :appointment_blocks do |t|
        t.references :appointment_calendar, null: false, foreign_key: true, index: { name: 'idx_appt_blocks_on_calendar_id' }
        t.datetime :starts_at, null: false
        t.datetime :ends_at, null: false
        t.string :reason
        t.timestamps
      end
    end

    unless index_exists?(:appointment_blocks, [:appointment_calendar_id, :starts_at, :ends_at], name: 'idx_appt_blocks_on_calendar_range')
      add_index :appointment_blocks, [:appointment_calendar_id, :starts_at, :ends_at],
                name: 'idx_appt_blocks_on_calendar_range'
    end
  end

  def create_appointment_bookings
    unless table_exists?(:appointment_bookings)
      create_table :appointment_bookings do |t|
        t.references :appointment_calendar, null: false, foreign_key: true, index: { name: 'idx_appt_bookings_on_calendar_id' }
        t.references :account, null: false, foreign_key: true
        t.references :contact, null: false, foreign_key: true
        t.references :conversation, foreign_key: true
        t.references :workflow_enrollment, foreign_key: true
        t.bigint :source_message_id
        t.datetime :starts_at, null: false
        t.datetime :ends_at, null: false
        t.string :status, null: false, default: 'confirmed'
        t.jsonb :metadata, null: false, default: {}
        t.timestamps
      end
    end

    add_foreign_key :appointment_bookings, :messages, column: :source_message_id unless foreign_key_exists?(:appointment_bookings, :messages, column: :source_message_id)

    unless index_exists?(:appointment_bookings, [:appointment_calendar_id, :starts_at], name: 'idx_appt_bookings_confirmed_slot')
      add_index :appointment_bookings, [:appointment_calendar_id, :starts_at],
                where: "status = 'confirmed'",
                name: 'idx_appt_bookings_confirmed_slot'
    end

    unless index_exists?(:appointment_bookings, [:account_id, :contact_id, :status, :starts_at], name: 'idx_appt_bookings_account_contact_status_start')
      add_index :appointment_bookings, [:account_id, :contact_id, :status, :starts_at],
                name: 'idx_appt_bookings_account_contact_status_start'
    end

    unless index_exists?(:appointment_bookings, [:appointment_calendar_id, :contact_id, :starts_at], name: 'idx_appt_bookings_unique_contact_slot')
      add_index :appointment_bookings, [:appointment_calendar_id, :contact_id, :starts_at],
                unique: true,
                where: "status = 'confirmed'",
                name: 'idx_appt_bookings_unique_contact_slot'
    end

    unless index_exists?(:appointment_bookings, :source_message_id, name: 'idx_appt_bookings_source_message')
      add_index :appointment_bookings, :source_message_id,
                unique: true,
                where: 'source_message_id IS NOT NULL',
                name: 'idx_appt_bookings_source_message'
    end

    add_index :appointment_bookings, [:account_id, :starts_at] unless index_exists?(:appointment_bookings, [:account_id, :starts_at])
  end
end
