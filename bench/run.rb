# frozen_string_literal: true

# Usage: ruby bench/run.rb
# Breaks each saved page in every possible place and counts the wrong answers
# that no one would notice: different data delivered as if it were right.
require "etc"
require "json"
require_relative "../lib/extract_verdict"
require_relative "mutations"
require_relative "naive"

DEBIAN = ->(query) { ["#psearchres", ->(html) { ExtractVerdict::DebianPackages.call(html, query:) }, Naive.method(:debian)] }
PUBMED_REGION = "#id_term, .search-results > .top-wrapper .results-amount, .search-results > section"
PUBMED = ->(query) { [PUBMED_REGION, ->(html) { ExtractVerdict::PubMed.call(html, query:) }, Naive.method(:pubmed)] }

PAGES = {
  "debian_nokogiri" => DEBIAN["nokogiri"],
  "debian_ruby_xml" => DEBIAN["ruby xml"],
  "debian_no_results" => DEBIAN["zzqqxx"],
  "debian_too_generic" => DEBIAN["kernel"],
  "debian_virtual_package" => DEBIAN["bind9"],
  "debian_emacs" => DEBIAN["emacs"],
  "debian_python3_suppressed" => DEBIAN["python3"],
  "pubmed_typo" => PUBMED["diabetis melitus treatment"],
  "pubmed_ignored_term" => PUBMED["headache zzqqxxyy"],
  "pubmed_citation_match" => PUBMED["Global burden of 369 diseases and injuries in 204 countries and territories"],
  "pubmed_suggestion" => PUBMED["web scraping"],
  "pubmed_two_results" => PUBMED["33069326 32015507"],
  "pubmed_no_results" => PUBMED["zzqqxxyy"],
  "hacker_news" => ["#bigbox", ->(html) { ExtractVerdict::HackerNews.call(html) }, Naive.method(:hacker_news)]
}.freeze

# :harmless  same data, same verdict
# :noticed   the extractor said something is wrong or missing
# :silent    wrong data or a better verdict than the page deserves
def outcome(before, after)
  return :harmless if after.with(reason: nil) == before.with(reason: nil)
  return :noticed if %i[layout_changed refused].include?(after.verdict)
  return :noticed if after.verdict == :query_changed && before.verdict != :query_changed
  return :noticed if before.verdict == :complete && after.verdict == :partial && (after.items - before.items).empty?

  :silent
end

def measure(name, part, parts)
  region, extractor, naive = PAGES.fetch(name)
  html = File.read("#{__dir__}/../test/fixtures/#{name}.html", mode: "rb", encoding: "UTF-8")
  before = extractor.call(html)
  naive_before = naive.call(html)
  Mutations.each(html, region, part:, parts:).with_object(Hash.new(0)) do |(mutation, broken), tally|
    found = outcome(before, extractor.call(broken))
    tally[found.to_s] += 1
    tally["silent: #{mutation}"] += 1 if found == :silent
    tally["naive"] += 1 if naive.call(broken) != naive_before
  end
end

def report(name, tally)
  total = tally.values_at("harmless", "noticed", "silent").compact.sum
  puts format("%-27s %5d changes  %5d noticed  %5d harmless  %3d silent | usual scraper: %d silent",
              name, total, *%w[noticed harmless silent naive].map { tally.fetch(it, 0) })
  tally.each { |key, count| puts "    #{key} (#{count})" if key.start_with?("silent: ") }
end

# With arguments, this process measures one share of one page and prints JSON.
if ARGV.any?
  puts JSON.generate(measure(ARGV[0], ARGV[1].to_i, ARGV[2].to_i))
else
  parts = 6
  jobs = Queue.new(PAGES.keys.product((0...parts).to_a))
  jobs.close
  tallies = Hash.new { |hash, name| hash[name] = Hash.new(0) }
  lock = Mutex.new
  workers = Array.new([Etc.nprocessors - 2, 1].max) do
    Thread.new do
      while (name, part = jobs.pop)
        share = JSON.parse(IO.popen([RbConfig.ruby, __FILE__, name, part.to_s, parts.to_s], &:read))
        lock.synchronize { share.each { |key, count| tallies[name][key] += count } }
      end
    end
  end
  workers.each(&:join)
  PAGES.each_key { report(it, tallies[it]) }
  report("total", tallies.values.reduce { |sum, tally| sum.merge(tally) { |_, a, b| a + b } })
end
