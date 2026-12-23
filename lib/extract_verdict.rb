# frozen_string_literal: true

require "nokogiri"

# Extracts items from search-like pages and says whether the list can be trusted.
module ExtractVerdict
  # What an extraction can end with:
  #   complete        the page itself confirms that every item was read
  #   empty           the site said, in its own words, that there are no results
  #   partial         items are valid, but the list is cut or cannot be proved whole
  #   query_changed   items are valid, but the site searched for something else
  #   refused         the site answered with an explicit error message
  #   layout_changed  the page does not have the expected structure; no items
  VERDICTS = %i[complete empty partial query_changed refused layout_changed].freeze

  # Raised inside an extractor when the page is not what it expects.
  class LayoutChanged < StandardError; end

  # `details` holds what a source says besides the items, such as the total.
  Result = Data.define(:verdict, :items, :reason, :details) do
    def initialize(details: {}, **) = super
  end
end

require_relative "extract_verdict/extractor"
require_relative "extract_verdict/debian_packages"
require_relative "extract_verdict/hacker_news"
require_relative "extract_verdict/pubmed"
