json.meta do
  json.count @bookings_count
  json.current_page @bookings.try(:current_page) || 1
end
json.payload do
  json.array! @bookings do |booking|
    json.partial! 'api/v1/accounts/appointment_bookings/partials/appointment_booking', booking: booking
  end
end
