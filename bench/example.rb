# frozen_string_literal: true

# Usage: ruby bench/example.rb
# One small redesign, a new tag for the score, seen by both scrapers.
require "json"
require_relative "../lib/extract_verdict"
require_relative "naive"

page = File.read("#{__dir__}/../test/fixtures/hacker_news.html", mode: "rb", encoding: "UTF-8")
redesigned = page.gsub(/<span class="score" id="score_\d+">/, '<span class="points">')

{ "before the change" => page, "after the change" => redesigned }.each do |moment, html|
  stories = Naive.hacker_news(html)
  result = ExtractVerdict::HackerNews.call(html)
  puts moment
  puts "  usual scraper    #{stories.size} stories, points: #{stories.first(4).map { it[:points] }.join(', ')}..."
  puts "  extract-verdict  #{result.verdict}: #{result.reason}"
end
