# frozen_string_literal: true

require "uri"
require_relative "pubmed_article"

module ExtractVerdict
  # Search results of pubmed.ncbi.nlm.nih.gov, a page that mixes blocks: results,
  # spelling corrections, warnings and articles found by citation.
  #
  # Proof of completeness: the page declares the total and lists the ids it shows.
  # The positions must be exactly the ones this page should have.
  #
  # When PubMed cannot answer a search it changes the search and shows results for
  # that. Those items are real, but they are not what was asked: query_changed.
  class PubMed < Extractor
    include PubMedArticle

    PER_PAGE = 10

    # Blocks that may appear in the page, in the section of results, and around
    # the articles. Anything else is a page we have never seen.
    PAGE_BLOCKS = %w[mobile-top-actions-bar top-wrapper timeline-filter selected-results-container search-results-navigator
                     matching-citations search-results-list bottom-pagination search-form-validation-errors].freeze
    RESULT_BLOCKS = %w[title applied-filters-message single-author-search-alert solr-message altered-search-explanation usa-sr-only
                       search-results-chunks search-results-paginator overlay].freeze
    CHUNK_BLOCKS = %w[title corrected-query-warning full-docsum last-page-alert cite].freeze

    # A message has two of these, so it is still found if one of them is renamed.
    MESSAGE_CLASSES = %w[query-error-message solr-message altered-search-explanation].freeze

    # The site says that it left out a part of the search.
    IGNORED = Regexp.union(
      /\AThe following terms? (?:was|were) (?:not found in PubMed|ignored): \S/,
      /\AUnknown fields? (?:was|were) ignored: \S/,
      /\ATerms must have at least \d+ characters before the first wildcard \*\. Wildcards? ignored: \S/
    )
    # The site explains how it searched, for exactly what was asked.
    EXPLAINED = Regexp.union(
      /\AQuoted phrases? not found in phrase index: \S/,
      /\AYour search was processed without automatic term mapping because it retrieved zero results\.\z/
    )

    def self.url(query, page: 1)
      "https://pubmed.ncbi.nlm.nih.gov/?#{URI.encode_www_form(term: query, page:)}"
    end

    def initialize(html, query:, page: 1)
      super(html)
      @query = query
      @page = page
    end

    private

    def extract
      blocks = known_blocks(one(@doc, "div.search-results"), PAGE_BLOCKS)
      error = blocks.find { it.classes.include?("search-form-validation-errors") }
      return result(:refused, [], clean(error.text)) if error && !clean(error.text).empty?

      searched = searched_query
      list = one(@doc, "section.search-results-list:not(.matching-citations)")
      ignored = ignored_parts(known_blocks(list, RESULT_BLOCKS))
      total = declared_total
      total.zero? ? without_results(ignored) : with_results(list, total, searched, ignored)
    end

    def known_blocks(node, known)
      node.element_children.each do |child|
        layout_changed!("unknown block: #{child.name}.#{child['class']}") unless child.classes.intersect?(known)
      end
    end

    # What PubMed searched for. It is in the search box, next to what was asked.
    def searched_query
      box = one(@doc, "input#id_term")
      layout_changed!("the page answers another query: #{box['value'].inspect}") unless clean(box["value"].to_s) == clean(@query)
      clean(attribute(box, "data-exact-query", /\S/).string)
    end

    def declared_total
      text = clean(one(@doc, ".top-wrapper .results-amount").text)
      return 0 if text == "No results were found."

      number(text[/\A([\d,]+) results?\z/, 1], "total")
    end

    def number(text, label)
      layout_changed!("unexpected #{label}: #{text.inspect}") unless text&.match?(/\A(?:\d+|\d{1,3}(?:,\d{3})+)\z/)
      text.delete(",").to_i
    end

    # Texts in which the site says that it did not search exactly what was asked.
    def ignored_parts(blocks)
      messages = blocks.select { it.classes.intersect?(MESSAGE_CLASSES) }
      messages.map { match(it, Regexp.union(IGNORED, EXPLAINED), "message").string }.grep(IGNORED)
    end

    def without_results(ignored)
      layout_changed!("no results, but there are articles") if @doc.at_css("article")
      return result(:query_changed, [], ignored.join(" ")) if ignored.any?

      result(:empty, [], "the site says there are no results")
    end

    def with_results(list, total, searched, ignored)
      return after_the_last(total) if list.css("article").empty? && first_position > total

      chunk = one(list, ".search-results-chunks > .search-results-chunk")
      correction = correction_in(known_blocks(chunk, CHUNK_BLOCKS), searched)
      items = articles(chunk, total)
      details = { total:, searched:, suggestion: correction[:suggestion], citation_matches: citation_matches }
      changes = [correction[:changed], *ignored].compact
      return result(:query_changed, items, changes.join(" "), details) if changes.any?

      result(:complete, items, "positions #{items.first[:position]} to #{items.last[:position]} of #{total}", details)
    end

    def first_position = ((@page - 1) * PER_PAGE) + 1

    def positions(total) = (first_position..[first_position + PER_PAGE - 1, total].min).to_a

    def after_the_last(total) = result(:empty, [], "page #{@page} is after the last of #{total} results", { total: })

    # "Did you mean" only suggests. "Showing results for" means another search was
    # made, which the search box must confirm.
    def correction_in(blocks, searched)
      changed = searched != clean(@query)
      block, *others = blocks.select { it.classes.include?("corrected-query-warning") }
      layout_changed!("expected one correction, found #{others.size + 1}") if others.any?
      layout_changed!("searched #{searched.inspect} without saying so") if changed && block.nil?
      return {} unless block

      corrected = clean(attribute(block, "data-corrected-query", /\S/).string)
      return { suggestion: suggestion(block, corrected) } unless changed

      asked = Regexp.escape(clean(@query))
      ending = /Your search for #{asked} retrieved no results|Search for #{asked} instead \([\d,]+ results?\)/
      match(block, /\AShowing results for #{Regexp.escape(searched)} (?:#{ending})\z/, "correction")
      { changed: "showing results for #{searched.inspect}, not #{@query.inspect}" }
    end

    def suggestion(block, corrected)
      match(block, /\ADid you mean #{Regexp.escape(corrected)} \([\d,]+ results?\)\?\z/, "suggestion")
      corrected
    end

    def articles(chunk, total)
      same!("total", total, number(chunk["data-results-amount"], "total"))
      same!("page", @page, number(chunk["data-page-number"], "page"))
      items = chunk.css("> article").map { { position: position(it), **article(it) } }
      same!("positions", positions(total), items.map { it[:position] })
      same!("ids", chunk["data-chunk-ids"].to_s.split(",").map(&:to_i), items.map { it[:pmid] })
      items
    end

    def same!(label, expected, read)
      layout_changed!("expected #{label} #{expected}, read #{read}") unless read == expected
    end

    # Shown to the reader and repeated in the tag, counted from 1 on every page.
    def position(node)
      shown = number(clean(one(node, "span.position-number").text), "position")
      attribute(node, "data-rel-pos", /\A#{((shown - 1) % PER_PAGE) + 1}\z/)
      shown
    end

    def citation_matches
      section = @doc.at_css("section.matching-citations")
      return [] unless section

      found = section.css("article").map { article(it) }
      declared = match(one(section, ".usa-alert-text"), /\A(\d+) articles? found by citation matching\z/, "citation block")[1].to_i
      layout_changed!("citation block declares #{declared}, read #{found.size}") unless found.size == declared
      found
    end
  end
end
