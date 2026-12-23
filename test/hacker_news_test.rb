# frozen_string_literal: true

require_relative "test_helper"

class HackerNewsTest < Minitest::Test
  include PageHelpers

  def extract(html, page: 1) = ExtractVerdict::HackerNews.call(html, page:)

  def test_complete_with_the_ranks_of_a_full_page
    result = extract(page("hacker_news"))

    assert_verdict :complete, result
    assert_equal((1..30).to_a, result.items.map { it[:rank] })
    assert_equal(
      { rank: 1, id: 51_012_156, title: "Starship Caught", site: "space.com", type: "story", points: 808,
        author: "user1", comments: 453, published_at: "2026-12-22T19:46:26" },
      result.items.first.except(:url)
    )
  end

  def test_the_wrong_page_is_not_accepted
    assert_verdict :layout_changed, extract(page("hacker_news"), page: 2)
  end

  def test_missing_last_story_is_not_complete
    doc = Nokogiri::HTML5(page("hacker_news"))
    title = doc.css("tr.athing").last
    [title.next_element.next_element, title.next_element, title].each(&:remove)
    result = extract(doc.to_html)

    assert_verdict :partial, result
    assert_equal 29, result.items.size
  end

  def test_missing_middle_story
    doc = Nokogiri::HTML5(page("hacker_news"))
    title = doc.css("tr.athing")[14]
    [title.next_element.next_element, title.next_element, title].each(&:remove)
    assert_verdict :layout_changed, extract(doc.to_html)
  end

  # No saved page has a job post; this one is a story reduced to what they show.
  def test_job_post_only_has_an_age
    doc = Nokogiri::HTML5(page("hacker_news"))
    line = doc.at_css("span.subline")
    line.replace(line.at_css("span.age"))
    result = extract(doc.to_html)

    assert_verdict :complete, result
    assert_equal "job", result.items.first[:type]
    assert_nil result.items.first[:points]
  end

  def test_story_without_its_score_is_not_a_job_post
    html = change(page("hacker_news"), %r{<span class="score".*?</span>}, "")
    assert_verdict :layout_changed, extract(html)
  end
end
