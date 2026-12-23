# frozen_string_literal: true

# Usage: ruby monitor/check.rb [REPORT.md] [FOLDER FOR FAILED PAGES]
# Makes a few real searches with known answers and writes a report.
# Exit code: 0 all as expected, 1 a page could not be downloaded, 4 a site changed.
require_relative "../lib/extract_verdict/sources"

# The refused and changed searches matter as much as the good ones: a site that
# rewords "no results" breaks a scraper in silence.
EXPECTED = [
  { source: "debian", query: "nokogiri", verdict: :complete },
  { source: "debian", query: "zzqqxx", verdict: :empty },
  { source: "debian", query: "kernel", verdict: :refused },
  { source: "hacker-news", verdict: :complete },
  { source: "pubmed", query: "web scraping", verdict: :complete },
  { source: "pubmed", query: "zzqqxxyy", verdict: :empty },
  { source: "pubmed", query: "diabetis melitus treatment", verdict: :query_changed }
].freeze
PAUSE = 3

def check(search, folder)
  expected = search[:verdict]
  result = ExtractVerdict::Sources.read(search[:source], query: search[:query], save_failed: folder, expected:)
  { **search, status: result.verdict == expected ? :ok : :changed, found: result.verdict, reason: result.reason }
rescue ExtractVerdict::Fetch::Error => e
  { **search, status: :unreachable, found: "-", reason: e.message }
end

def report(rows)
  lines = rows.map do |row|
    cells = [row[:status], row[:source], row[:query] || "-", row[:verdict], row[:found], row[:reason]]
    "| #{cells.map { it.to_s.gsub('|', '\\|').gsub(/\s+/, ' ') }.join(' | ')} |"
  end
  ["| Status | Source | Search | Expected | Found | Reason |", "|---|---|---|---|---|---|", *lines].join("\n")
end

def exit_code(rows)
  statuses = rows.map { it[:status] }
  return 4 if statuses.include?(:changed)

  statuses.include?(:unreachable) ? 1 : 0
end

if $PROGRAM_NAME == __FILE__
  report_path, folder = ARGV
  rows = EXPECTED.each_with_index.map do |search, index|
    sleep PAUSE if index.positive?
    check(search, folder || "failed-pages")
  end
  puts report(rows)
  File.write(report_path, "#{report(rows)}\n") if report_path
  exit exit_code(rows)
end
