# frozen_string_literal: true

require_relative "test_helper"

class ExtractorTest < Minitest::Test
  class Buggy < ExtractVerdict::Extractor
    def extract = raise(NoMethodError, "bug")
  end

  class Title < ExtractVerdict::Extractor
    def extract = result(:complete, [one(@doc, "h1").text], "read")
  end

  # A bug in the extractor must not be reported as a change in the site.
  def test_bugs_are_not_hidden
    assert_raises(NoMethodError) { Buggy.call("") }
  end

  def test_two_matches_are_as_wrong_as_none
    assert_equal :complete, Title.call("<h1>a</h1>").verdict
    assert_equal "expected one h1, found 2", Title.call("<h1>a</h1><h1>b</h1>").reason
    assert_equal "expected one h1, found 0", Title.call("").reason
  end
end
