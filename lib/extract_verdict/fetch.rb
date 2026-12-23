# frozen_string_literal: true

require "net/http"

module ExtractVerdict
  # Downloads one page. A page that did not arrive is an error, never a verdict.
  module Fetch
    class Error < StandardError; end

    HEADERS = { "User-Agent" => "extract-verdict/0.2 (+https://github.com/Pauloh7/extract-verdict)" }.freeze
    NETWORK_ERRORS = [SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError].freeze

    module_function

    def get(url)
      uri = URI(url)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 30) do |http|
        http.get(uri.request_uri, HEADERS)
      end
      raise Error, "#{url} answered HTTP #{response.code} #{response['Location']}".strip unless response.is_a?(Net::HTTPOK)

      response.body.force_encoding(Encoding::UTF_8)
    rescue *NETWORK_ERRORS => e
      raise Error, "#{url} failed: #{e.class} #{e.message}"
    end
  end
end
