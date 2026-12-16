# frozen_string_literal: true

# Maps WhatsApp Cloud API delivery webhook values to Message#status enum keys.
module Whatsapp::DeliveryStatusNormalizer
  META_STATUS_TO_MESSAGE_STATUS = {
    'played' => 'read'
  }.freeze

  MESSAGE_STATUSES = %w[sent delivered read failed].freeze

  def self.normalize(raw)
    status = raw.to_s
    return META_STATUS_TO_MESSAGE_STATUS[status] if META_STATUS_TO_MESSAGE_STATUS.key?(status)
    return status if MESSAGE_STATUSES.include?(status)

    nil
  end
end