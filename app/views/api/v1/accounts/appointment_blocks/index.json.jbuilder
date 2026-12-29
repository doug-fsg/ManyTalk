json.payload do
  json.array! @blocks do |block|
    json.id block.id
    json.starts_at block.starts_at
    json.ends_at block.ends_at
    json.reason block.reason
  end
end
