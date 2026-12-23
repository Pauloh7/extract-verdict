# frozen_string_literal: true

require_relative "test_helper"
require_relative "../bench/mutations"

# A small, fast version of bench/run.rb that fails when a wrong answer slips by.
class MutationsTest < Minitest::Test
  include PageHelpers

  { "debian_nokogiri" => "nokogiri", "debian_no_results" => "zzqqxx", "debian_too_generic" => "kernel",
    "debian_virtual_package" => "bind9" }.each do |name, query|
    define_method("test_no_silent_error_in_#{name}") do
      extract = ->(html) { ExtractVerdict::DebianPackages.call(html, query:) }
      html = page(name)
      original = extract.call(html)
      changes = Mutations.each(html, "#psearchres").map do |mutation, broken|
        result = extract.call(broken)
        next if %i[layout_changed refused].include?(result.verdict)

        assert_equal [original.verdict, original.items], [result.verdict, result.items], mutation
      end
      assert_operator changes.size, :>, 100
    end
  end
end
