# frozen_string_literal: true

require_relative "test_helper"

class DebianPackagesTest < Minitest::Test
  include PageHelpers

  def extract(html, query) = ExtractVerdict::DebianPackages.call(html, query:)

  def test_complete_when_the_declared_total_was_read
    result = extract(page("debian_nokogiri"), "nokogiri")

    assert_verdict :complete, result
    assert_equal(%w[ruby-nokogiri ruby-nokogiri-diff], result.items.map { it[:name] })
    assert_equal(
      { name: "ruby-nokogiri-diff", suite: "trixie", virtual: false, section: "ruby",
        description: "calculate the differences between two XML/HTML documents", area: nil,
        versions: [{ version: "0.2.0-1.1", architectures: ["all"], security: false }], provided_by: [] },
      result.items.last
    )
  end

  def test_empty_only_with_the_message_of_the_site
    assert_verdict :empty, extract(page("debian_no_results"), "zzqqxx")

    without_message = change(page("debian_no_results"), "Sorry, your search gave no results", "")
    assert_verdict :layout_changed, extract(without_message, "zzqqxx")
  end

  def test_partial_when_the_site_warns_about_suppressed_results
    result = extract(page("debian_python3_suppressed"), "python3")

    assert_verdict :partial, result
    assert_equal 68, result.items.size
  end

  def test_a_refused_search_is_not_an_empty_one
    assert_verdict :refused, extract(page("debian_too_generic"), "kernel")
    assert_verdict :refused, extract(page("debian_error"), "a")
  end

  def test_virtual_package_and_providers
    virtual = extract(page("debian_virtual_package"), "bind9").items.find { it[:virtual] }
    assert_equal({ name: "bind9utils", suite: "trixie", virtual: true, provided_by: ["bind9-utils"] }, virtual)

    emacs = extract(page("debian_emacs"), "emacs").items.first
    assert_equal %w[emacs-gtk emacs-lucid emacs-nox emacs-pgtk], emacs[:provided_by]
    assert emacs[:versions].first[:security]
  end

  def test_the_answer_to_another_query_is_not_accepted
    assert_verdict :layout_changed, extract(page("debian_nokogiri"), "rails")
  end

  def test_total_that_does_not_match
    more = change(page("debian_nokogiri"), "<strong>2</strong>", "<strong>3</strong>")
    result = extract(more, "nokogiri")

    assert_verdict :layout_changed, result
    assert_empty result.items
    assert_equal "page declares 3 packages, read 2", result.reason
  end

  def test_two_fields_glued_together
    glued = change(page("debian_nokogiri"), "<br>1.18.2", " 1.18.2")
    assert_verdict :layout_changed, extract(glued, "nokogiri")
  end

  def test_pages_that_are_something_else
    ["", "<html></html>", "<h1>Just a moment...</h1>"].each do |html|
      assert_verdict :layout_changed, extract(html, "nokogiri")
    end
  end
end
