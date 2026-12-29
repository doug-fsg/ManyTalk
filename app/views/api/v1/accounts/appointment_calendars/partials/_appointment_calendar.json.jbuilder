json.id calendar.id
json.name calendar.name
json.timezone calendar.timezone
json.status calendar.status
json.visibility calendar.visibility
json.settings calendar.settings
json.inbox_ids calendar.appointment_calendar_inboxes.map(&:inbox_id)
json.member_ids calendar.appointment_calendar_members.map(&:user_id)
json.hours calendar.appointment_calendar_hours.sort_by(&:day_of_week) do |hour|
  json.day_of_week hour.day_of_week
  json.closed_all_day hour.closed_all_day
  json.open_all_day hour.open_all_day
  json.open_hour hour.open_hour
  json.open_minutes hour.open_minutes
  json.close_hour hour.close_hour
  json.close_minutes hour.close_minutes
end
json.created_at calendar.created_at
json.updated_at calendar.updated_at
