# frozen_string_literal: true

require "uri"

module ExtractVerdict
  # Package search of packages.debian.org, by package name, in a single suite.
  #
  # Proof of completeness: the page declares how many packages it found.
  class DebianPackages < Extractor
    SUMMARY = /
      \AYou\ have\ searched\ for\ packages\ that\ names\ contain\ (?<query>.+)
      \ in\ suite\(s\)\ \S+,\ .+\ architectures\.(?:\ Found\ (?<total>\d+)\ matching\ packages\.)?\z
    /x
    NO_RESULTS = /\ASorry, your search gave no results\z/
    # The site's own warning that the list may be cut.
    SUPPRESSED = /some results might have been suppressed/
    # The site refuses the search. There may be many results: this is not "empty".
    TOO_GENERIC = /\AYour keyword was too generic\. ?Please consider/
    ARCHITECTURES = /[a-z][a-z0-9-]*(?: [a-z][a-z0-9-]*)*/
    HEADLINE = /\A\((?<section>[^()\s]+)\): (?<description>.+?)(?: \[(?<area>contrib|non-free|non-free-firmware)\])?\z/
    VERSION = /\A(?<version>\d\S*)(?: \[(?<marker>security)\])?: (?<architectures>#{ARCHITECTURES})\z/
    # Signs that two lines were glued together or that a marker changed.
    BROKEN_DESCRIPTION = /\s\d\S*(?: \[\w*\])?: #{ARCHITECTURES}\z|\[[^\[\]]*\]\z/
    # A virtual package has no version of its own, only packages that provide it.
    VIRTUAL = ": Virtual package"

    def self.url(query, suite: "stable")
      parameters = { keywords: query, searchon: "names", suite:, section: "all", lang: "en" }
      "https://packages.debian.org/search?#{URI.encode_www_form(parameters)}"
    end

    def initialize(html, query:)
      super(html)
      @query = query
    end

    private

    def extract
      error = @doc.at_css("#content .perror")
      return result(:refused, [], clean(error.text)) if error && !clean(error.text).empty?

      nodes = content(one(@doc, "#psearchres"))
      total = declared_total(nodes.shift)
      total ? with_results(nodes, total) : without_results(nodes)
    end

    # Reads the summary line and checks that the page answers our query.
    def declared_total(summary)
      layout_changed!("no summary line") unless summary&.name == "p"
      found = match(summary, SUMMARY, "summary")
      layout_changed!("the page answers another query: #{found[:query]}") unless found[:query] == clean(@query)
      found[:total]&.to_i
    end

    # Without a total, only the site's own message can explain the page, and
    # nothing else may be there. "No results" is never concluded from absence.
    def without_results(nodes)
      layout_changed!("no total and no single message") unless nodes.one?
      message = clean(nodes.first.text)
      return result(:refused, [], message) if message.match?(TOO_GENERIC)

      match(nodes.first, NO_RESULTS, "message")
      result(:empty, [], "the site says there are no results")
    end

    def with_results(nodes, total)
      notes, nodes = nodes.partition { |node| node.name == "div" && node["class"] == "note" }
      items = packages(nodes.reject { |node| section_title?(node) })
      layout_changed!("page declares #{total} packages, read #{items.size}") unless items.size == total
      layout_changed!("repeated package") unless items.uniq { it[:name] }.size == total
      return result(:complete, items, "read all #{total} declared packages") if notes.empty?

      notes.each { |note| match(note, SUPPRESSED, "note") }
      result(:partial, items, "the site warns that results may have been suppressed")
    end

    def section_title?(node) = node.name == "h2" && ["Exact hits", "Other hits"].include?(clean(node.text))

    # Results are flat: a title (h3) followed by its list (ul), and nothing else.
    def packages(nodes)
      nodes.each_slice(2).map do |title, list|
        layout_changed!("expected h3 + ul, found #{title.name} + #{list&.name}") unless [title.name, list&.name] == %w[h3 ul]
        package(match(title, /\APackage (\S+)\z/, "title")[1], list)
      end
    end

    def package(name, list)
      entry, *others = content(list)
      layout_changed!("expected one entry for #{name}") unless entry&.name == "li" && others.empty?
      link, *rest = content(entry)
      suite = package_link(link, name)
      headline, *versions = lines(rest)
      return { name:, suite:, virtual: true, provided_by: providers(versions, rest, "provided by: ") } if headline == VIRTUAL

      provided_by = versions.last.start_with?("also provided by: ") ? providers([versions.pop], rest, "also provided by: ") : []
      layout_changed!("no version for #{name}") if versions.empty?
      { name:, suite:, virtual: false, **details(headline), versions: versions.map { version(it) }, provided_by: }
    end

    # The link repeats the package name, so it must agree with the title.
    def package_link(link, name)
      layout_changed!("no link for #{name}") unless link&.name == "a"
      suite = suite_in(link, name)
      match(link, /\A#{Regexp.escape(suite)}(?: \(\w+\))?\z/, "suite")
      suite
    end

    # The suite in a link to a package, after checking that it is the right one.
    def suite_in(link, name)
      path = attribute(link, "href", %r{\A/en/(?<suite>[^/]+)/(?<name>[^/]+)\z})
      layout_changed!("#{name} has a link to #{path[:name]}") unless URI.decode_uri_component(path[:name]) == name
      path[:suite]
    end

    # The entry is plain text split by <br>: a headline, then one line per version.
    def lines(nodes)
      lines = nodes.slice_when { |_, after| after.name == "br" }.map { |line| clean(line.map(&:text).join) }
      layout_changed!("entry with a single line") if lines.size < 2
      lines
    end

    # The names come from the links and must add up to the text of the only line.
    def providers(lines, nodes, prefix)
      links = nodes.reverse.take_while { |node| node.name != "br" }.reverse.select { |node| node.name == "a" }
      names = links.map { |link| clean(link.text) }
      layout_changed!("unexpected providers: #{lines.inspect}") if names.empty? || lines != [prefix + names.join(", ")]
      links.zip(names) { |link, name| suite_in(link, name) }
      names
    end

    def details(line)
      found = line.match(HEADLINE)
      layout_changed!("unexpected headline: #{line.inspect}") if found.nil? || found[:description].match?(BROKEN_DESCRIPTION)
      { section: found[:section], description: found[:description], area: found[:area] }
    end

    def version(line)
      found = line.match(VERSION) || layout_changed!("unexpected version: #{line.inspect}")
      { version: found[:version], architectures: found[:architectures].split, security: !found[:marker].nil? }
    end
  end
end
