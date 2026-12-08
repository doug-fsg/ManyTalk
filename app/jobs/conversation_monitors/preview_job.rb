# frozen_string_literal: true

class ConversationMonitors::PreviewJob < ApplicationJob
  queue_as :default

  def self.cache_key(account_id, user_id, token)
    format('conversation_monitors:preview:%<account>s:%<user>s:%<token>s', account: account_id, user: user_id, token: token)
  end

  def self.write(key, payload)
    Redis::Alfred.setex(key, payload.to_json, 10.minutes.to_i)
  end

  def self.read(key)
    raw = Redis::Alfred.get(key)
    return unless raw

    JSON.parse(raw).with_indifferent_access
  rescue JSON::ParserError
    nil
  end

  def perform(account_id, user_id, token, condition)
    key = self.class.cache_key(account_id, user_id, token)
    result = ConversationMonitors::Preview.run(account_id: account_id, condition: condition)
    self.class.write(key, result.merge(status: 'complete'))
  rescue StandardError => e
    self.class.write(key, { status: 'error', error: e.message })
  end
end