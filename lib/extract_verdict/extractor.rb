# frozen_string_literal: true

module ExtractVerdict
  # Base class. A subclass implements #extract and returns a Result; any helper
  # below that does not find exactly what it expects ends the extraction.
  class Extractor
    def self.call(html, **) = new(html, **).call

    def initialize(html)
      # HTML5 parsing builds the same tree a browser does, <tbody> included.
      @doc = Nokogiri::HTML5(html)
    end

    # Only LayoutChanged becomes a verdict. Any other exception is a bug in the
    # extractor and must reach the caller.
    def call
      extract
    rescue LayoutChanged => e
      Result.new(verdict: :layout_changed, items: [], reason: e.message)
    end

    private

    def result(verdict, items, reason, details = {}) = Result.new(verdict:, items:, reason:, details:)

    def layout_changed!(message) = raise(LayoutChanged, message)

    # The single element that matches the selector. Zero or two are both wrong:
    # taking the first of two is how a scraper silently reads the wrong field.
    def one(node, selector)
      found = node.css(selector)
      layout_changed!("expected one #{selector}, found #{found.size}") unless found.one?
      found.first
    end

    # The text of a node, checked against a pattern. Returns the MatchData.
    def match(node, pattern, label)
      text = clean(node.text)
      text.match(pattern) || layout_changed!("unexpected #{label}: #{text[0, 80].inspect}")
    end

    def attribute(node, name, pattern)
      node[name]&.match(pattern) || layout_changed!("unexpected #{name}: #{node[name].inspect}")
    end

    # Collapses whitespace, non-breaking spaces included.
    def clean(text) = text.gsub(/[[:space:]]+/, " ").strip

    # Child nodes without blank text and comments.
    def content(node)
      node.children.reject { |child| child.comment? || (child.text? && clean(child.text).empty?) }
    end
  end
end
