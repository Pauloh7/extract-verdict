# frozen_string_literal: true

require "fileutils"
require_relative "../extract_verdict"
require_relative "fetch"

module ExtractVerdict
  # The sources by name, for the command line and the daily check.
  module Sources
    EXTRACTORS = { "debian" => DebianPackages, "pubmed" => PubMed, "hacker-news" => HackerNews }.freeze

    module_function

    # Downloads a page and reads it. With `save_failed`, a page that changed is kept
    # in that folder: it becomes the test that the correction must pass. A page has
    # changed when the extractor says so, or when the verdict is not the `expected`.
    def read(source, query: nil, page: 1, save_failed: nil, expected: nil)
      extractor = EXTRACTORS.fetch(source)
      html = Fetch.get(url(extractor, query, page))
      result = extractor.call(html, **options(extractor, query, page))
      changed = result.verdict == :layout_changed || (expected && result.verdict != expected)
      save(html, source, save_failed) if save_failed && changed
      result
    end

    def url(extractor, query, page)
      return extractor.url(page:) if extractor == HackerNews

      extractor == PubMed ? extractor.url(query, page:) : extractor.url(query)
    end

    def options(extractor, query, page)
      { DebianPackages => { query: }, PubMed => { query:, page: }, HackerNews => { page: } }.fetch(extractor)
    end

    def save(html, source, folder)
      FileUtils.mkdir_p(folder)
      path = File.join(folder, "#{source}-#{Time.now.utc.strftime('%Y%m%dT%H%M%S%L')}.html")
      File.binwrite(path, html)
      path
    end
  end
end
