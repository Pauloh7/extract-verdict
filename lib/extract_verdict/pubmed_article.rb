# frozen_string_literal: true

module ExtractVerdict
  # How PubMed shows one article, in the results and in the citation block.
  module PubMedArticle
    # What may appear in the citation. Anything else is a page we have never seen.
    CITATION_PARTS = %w[docsum-authors docsum-journal-citation citation-part docsum-comments-correction
                        full-authors-abstract-link-container].freeze

    private

    def article(node)
      pmid = match(one(node, ".docsum-pmid"), /\A\d+\z/, "PMID")[0]
      link = one(node, "a.docsum-title")
      attribute(link, "href", %r{\A/#{pmid}/\z})
      known_blocks(one(node, ".docsum-citation"), CITATION_PARTS)
      { pmid: pmid.to_i, title: title(link), **citation(node) }
    end

    # The title appears only once, so there is nothing to compare it with. Damage is
    # only noticed when it leaves a mark: an empty tag, the same tag twice in a row,
    # or nothing but the highlighted words. A highlighted word that vanishes is not.
    def title(link)
      plain = link.children.any? { it.text? && !clean(it.text).empty? }
      layout_changed!("damaged title: #{clean(link.text)[0, 80].inspect}") if !plain || link.css("*").any? { damaged?(it) }
      link.text.strip
    end

    def damaged?(tag)
      twin = tag.next_sibling
      clean(tag.text).empty? || (twin&.element? && twin.text == tag.text)
    end

    # Authors and journal come twice, in a long and in a short form that must agree.
    # The articles found by citation only have the short one.
    def citation(node)
      { authors: long_form(node, "authors", /(?: et al\.(?: Among authors: .+)?|\.)\z/),
        journal: long_form(node, "journal-citation", /\.\z/) }
    end

    def long_form(node, name, ending)
      short = clean(one(node, ".docsum-#{name}.short-#{name}").text)
      layout_changed!("no #{name}") if short.empty?
      return short if node.ancestors(".matching-citations").any?

      long = clean(one(node, ".docsum-#{name}.full-#{name}").text)
      layout_changed!("#{name}: #{long.inspect} and #{short.inspect}") unless long.sub(" [Preprint]", "").start_with?(short.sub(ending, ""))
      long
    end
  end
end
