# frozen_string_literal: true

require "tmpdir"
require_relative "test_helper"
require_relative "../lib/extract_verdict/sources"
require_relative "../monitor/check"

# Runs without network: Fetch.get is replaced by a saved page.
class SourcesTest < Minitest::Test
  include PageHelpers

  def with_page(answer)
    original = ExtractVerdict::Fetch.method(:get)
    ExtractVerdict::Fetch.define_singleton_method(:get) { |_url| answer.respond_to?(:call) ? answer.call : answer }
    Dir.mktmpdir { |folder| yield File.join(folder, "failed") }
  ensure
    ExtractVerdict::Fetch.define_singleton_method(:get, original)
  end

  def nokogiri = { source: "debian", query: "nokogiri", verdict: :complete }

  def test_a_good_page_is_not_saved
    with_page(page("debian_nokogiri")) do |folder|
      assert_equal :ok, check(nokogiri, folder)[:status]
      refute_path_exists folder
    end
  end

  def test_a_changed_page_is_saved_as_it_came
    broken = change(page("debian_nokogiri"), 'id="psearchres"', 'id="results"')
    with_page(broken) do |folder|
      row = check(nokogiri, folder)
      saved = Dir["#{folder}/*.html"]

      assert_equal %i[changed layout_changed], row.values_at(:status, :found)
      assert_equal([broken.b], saved.map { File.binread(it) })
    end
  end

  def test_an_unexpected_verdict_is_a_change_too
    with_page(page("debian_no_results")) do |folder|
      row = check({ source: "debian", query: "zzqqxx", verdict: :complete }, folder)

      assert_equal %i[changed empty], row.values_at(:status, :found)
      assert_equal 1, Dir["#{folder}/*.html"].size
    end
  end

  def test_a_page_that_did_not_arrive_says_nothing_about_the_layout
    with_page(-> { raise ExtractVerdict::Fetch::Error, "HTTP 503" }) do |folder|
      row = check(nokogiri, folder)

      assert_equal :unreachable, row[:status]
      assert_equal 1, exit_code([{ status: :ok }, row])
      refute_path_exists folder
    end
  end

  def test_exit_code_and_report
    assert_equal 0, exit_code([{ status: :ok }])
    assert_equal 4, exit_code([{ status: :unreachable }, { status: :changed }])
    row = { status: :ok, source: "debian", query: "a|b", verdict: :empty, found: :empty, reason: "two\nlines" }
    assert_equal '| ok | debian | a\|b | empty | empty | two lines |', report([row]).lines.last
  end
end
