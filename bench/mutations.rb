# frozen_string_literal: true

require "nokogiri"

# Breaks a page in one place at a time, the way a redesign or a bad download does.
module Mutations
  module_function

  ON_ELEMENT = {
    "delete element" => lambda(&:remove),
    "delete its text" => ->(node) { node.children.select { |c| c.text? && !c.text.strip.empty? }.each(&:remove) },
    "change tag" => ->(node) { node.name = "section" },
    "rename class" => ->(node) { node["class"] = "renamed" if node["class"] },
    "drop attributes" => ->(node) { node.attribute_nodes.each(&:remove) },
    "unwrap" => ->(node) { node.replace(node.children) },
    "duplicate" => ->(node) { node.add_next_sibling(node.dup) },
    "swap with next" => ->(node) { node.next_element&.add_next_sibling(node) }
  }.freeze

  # Yields [name of the mutation, broken HTML] for every element inside `region`.
  # `part` of `parts` takes a share of the elements, so shares can run in parallel.
  def each(html, region, part: 0, parts: 1)
    return enum_for(:each, html, region, part:, parts:) unless block_given?

    page = Nokogiri::HTML5(html)
    count = page.css("#{region}, #{region} *").size
    original = page.to_html
    (part...count).step(parts) do |index|
      ON_ELEMENT.each do |name, change|
        doc = page.dup
        change.call(doc.css("#{region}, #{region} *")[index])
        broken = doc.to_html
        yield name, broken unless broken == original
      end
    end
    return unless part.zero? # the changes below are few and affect the whole page

    each_renamed_class(html, region) { |broken| yield "rename class everywhere", broken }
    each_cut(html) { |broken| yield "cut download", broken }
  end

  def each_renamed_class(html, region)
    Nokogiri::HTML5(html).css("#{region} [class]").flat_map(&:classes).uniq.each do |name|
      doc = Nokogiri::HTML5(html)
      doc.css(".#{name}").each { |node| node["class"] = node["class"].gsub(name, "renamed") }
      yield doc.to_html
    end
  end

  # The connection drops: the page ends at each 1% of its size.
  def each_cut(html) = (1..99).each { |percent| yield html.byteslice(0, html.bytesize * percent / 100).scrub("") }
end
