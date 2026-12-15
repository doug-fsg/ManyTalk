# frozen_string_literal: true

module PlatformAi
  module Billing
    class ReconciliationJob < ApplicationJob
      queue_as :low

      def perform
        Reconciliation.call
      end
    end
  end
end