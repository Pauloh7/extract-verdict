# frozen_string_literal: true

require "nokogiri"

# What a usual scraper looks like: find the rows, read what is there, move on.
# It reads the same fields as the real extractors, for comparison only.
module Naive
  module_function

  def debian(html)
    doc = Nokogiri::HTML5(html)
    doc.css("#psearchres h3").map do |title|
      entry = title.next_element&.at_css("li")
      { name: title.text.sub("Package ", ""), suite: entry&.[]("class"), text: entry&.text&.split&.join(" ") }
    end
  end

  def pubmed(html)
    Nokogiri::HTML5(html).css(".search-results-chunk article").map do |row|
      link = row.at_css(".docsum-title")
      { position: row.at_css(".position-number")&.text.to_i, pmid: row.at_css(".docsum-pmid")&.text, title: link&.text&.strip,
        authors: row.at_css(".full-authors")&.text, journal: row.at_css(".full-journal-citation")&.text }
    end
  end

  def hacker_news(html)
    Nokogiri::HTML5(html).css("tr.athing").map do |row|
      details = row.next_element
      link = row.at_css(".titleline a")
      { rank: row.at_css(".rank")&.text.to_i, id: row["id"], title: link&.text, url: link&.[]("href"),
        site: row.at_css(".sitestr")&.text, points: details&.at_css(".score")&.text.to_i,
        author: details&.at_css("a[href^=user]")&.text, comments: details&.css("a")&.last&.text.to_i,
        published_at: details&.at_css(".age")&.[]("title") }
    end
  end
end
