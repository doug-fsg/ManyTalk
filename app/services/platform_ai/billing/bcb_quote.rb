# frozen_string_literal: true

module PlatformAi
  module Billing
    class BcbQuote
      ENDPOINT = 'https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/CotacaoDolarDia(dataCotacao=@dataCotacao)'
      LOOKBACK_DAYS = 5
      TIMEOUT_SECONDS = 5

      def self.fetch(date: Date.current, client: HTTParty)
        LOOKBACK_DAYS.times do |offset|
          rate = quote_on(date - offset, client)
          return rate if rate
        end
        nil
      rescue StandardError => e
        Rails.logger.warn("platform_ai_bcb_fx_failed error=#{e.class}")
        nil
      end

      def self.quote_on(date, client)
        response = client.get(
          ENDPOINT,
          query: {
            '@dataCotacao' => "'#{date.strftime('%m-%d-%Y')}'",
            '$top' => 1,
            '$orderby' => 'dataHoraCotacao desc',
            '$format' => 'json',
            '$select' => 'cotacaoVenda'
          },
          timeout: TIMEOUT_SECONDS
        )
        return unless response.respond_to?(:success?) ? response.success? : false

        venda = response.parsed_response.dig('value', 0, 'cotacaoVenda')
        return if venda.blank?

        BigDecimal(venda.to_s)
      end
      private_class_method :quote_on
    end
  end
end
