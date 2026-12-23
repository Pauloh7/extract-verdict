# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/extract_verdict"

module PageHelpers
  def page(name) = File.read("#{__dir__}/fixtures/#{name}.html", mode: "rb", encoding: "UTF-8")

  # Changes a page and fails if the change did not happen, so that no test
  # passes just because its target is not on the page.
  def change(html, from, to)
    changed = html.sub(from, to)
    refute_equal html, changed, "the test did not change the page"
    changed
  end

  def assert_verdict(expected, result)
    assert_equal expected, result.verdict, result.reason
  end
end
