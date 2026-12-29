json.payload do
  json.array! @calendars do |calendar|
    json.partial! 'api/v1/accounts/appointment_calendars/partials/appointment_calendar', calendar: calendar
  end
end
