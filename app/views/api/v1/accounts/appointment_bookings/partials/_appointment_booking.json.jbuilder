json.id booking.id
json.appointment_calendar_id booking.appointment_calendar_id
json.calendar_name booking.appointment_calendar&.name
json.account_id booking.account_id
json.contact_id booking.contact_id
json.conversation_id booking.conversation_id
json.starts_at booking.starts_at
json.ends_at booking.ends_at
json.status booking.status
json.metadata booking.metadata
json.contact do
  if booking.contact
    json.id booking.contact.id
    json.name booking.contact.name
    json.phone_number booking.contact.phone_number
  end
end
json.created_at booking.created_at
json.updated_at booking.updated_at
