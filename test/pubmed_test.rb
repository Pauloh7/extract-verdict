# frozen_string_literal: true

require_relative "test_helper"

class PubMedTest < Minitest::Test
  include PageHelpers

  def extract(html, query, page: 1) = ExtractVerdict::PubMed.call(html, query:, page:)
  def two_results = page("pubmed_two_results")
  def extract_two(html) = extract(html, "33069326 32015507")

  def test_complete_when_positions_and_ids_match_the_page
    result = extract_two(two_results)

    assert_verdict :complete, result
    assert_equal([1, 2], result.items.map { it[:position] })
    assert_equal 2, result.details[:total]
    assert_equal(
      { position: 2, pmid: 32_015_507,
        title: "A pneumonia outbreak associated with a new coronavirus of probable bat origin." },
      result.items.last.slice(:position, :pmid, :title)
    )
    assert result.items.last[:journal].start_with?("Nature. 2020 Mar;")
  end

  def test_corrected_search_is_not_the_search_that_was_made
    result = extract(page("pubmed_typo"), "diabetis melitus treatment")

    assert_verdict :query_changed, result
    assert_equal 10, result.items.size
    assert_equal "diabetes mellitus treatment", result.details[:searched]
  end

  def test_corrected_search_without_its_warning
    doc = Nokogiri::HTML5(page("pubmed_typo"))
    doc.at_css("#spell-check-warning").remove
    assert_verdict :layout_changed, extract(doc.to_html, "diabetis melitus treatment")
  end

  def test_ignored_term
    result = extract(page("pubmed_ignored_term"), "headache zzqqxxyy")

    assert_verdict :query_changed, result
    assert_equal "The following term was not found in PubMed: zzqqxxyy", result.reason
  end

  def test_suggestion_does_not_change_the_search
    result = extract(page("pubmed_suggestion"), "web scraping")

    assert_verdict :complete, result
    assert_equal "web scribing", result.details[:suggestion]
  end

  def test_citation_match_is_kept_apart_from_the_results
    query = "Global burden of 369 diseases and injuries in 204 countries and territories"
    result = extract(page("pubmed_citation_match"), query)

    assert_verdict :complete, result
    assert_equal 8, result.items.size
    assert_equal([33_069_326], result.details[:citation_matches].map { it[:pmid] })
  end

  def test_empty_needs_the_message_of_the_site
    html = page("pubmed_no_results")
    assert_verdict :empty, extract(html, "zzqqxxyy")
    assert_verdict :layout_changed, extract(change(html, "No results were found.", "Nothing here."), "zzqqxxyy")
  end

  def test_page_of_another_search_or_another_page
    assert_verdict :layout_changed, extract(two_results, "another search")
    assert_verdict :layout_changed, extract(page("pubmed_suggestion"), "web scraping", page: 2)
  end

  def test_page_after_the_last_result
    doc = Nokogiri::HTML5(two_results)
    doc.at_css(".search-results-chunks").remove
    result = extract(doc.to_html, "33069326 32015507", page: 2)

    assert_verdict :empty, result
    assert_equal "page 2 is after the last of 2 results", result.reason
    assert_verdict :layout_changed, extract_two(doc.to_html)
  end

  def test_missing_article
    doc = Nokogiri::HTML5(two_results)
    doc.css("article").last.remove
    assert_verdict :layout_changed, extract_two(doc.to_html)
  end

  def test_unknown_block_is_not_skipped
    html = change(two_results, "<article", '<div class="sponsored">Ad</div><article')
    result = extract_two(html)

    assert_verdict :layout_changed, result
    assert_equal "unknown block: div.sponsored", result.reason
  end

  def test_a_title_reduced_to_its_highlighted_words
    doc = Nokogiri::HTML5(page("pubmed_suggestion"))
    doc.at_css("article a.docsum-title").children.select(&:text?).each(&:remove)
    assert_verdict :layout_changed, extract(doc.to_html, "web scraping")
  end

  def test_authors_must_agree_with_the_short_form
    assert_verdict :layout_changed, extract_two(change(two_results, "Zhou P, Yang XL", "Yang XL"))
  end
end
