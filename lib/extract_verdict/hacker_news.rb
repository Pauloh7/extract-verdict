# frozen_string_literal: true

module ExtractVerdict
  # Story list of news.ycombinator.com.
  #
  # The page declares no total. Proof of completeness: a page holds 30 stories
  # and numbers them, so the ranks must be exactly the ones this page should have.
  class HackerNews < Extractor
    PER_PAGE = 30

    def self.url(page: 1) = "https://news.ycombinator.com/news?p=#{page}"

    def initialize(html, page: 1)
      super(html)
      @first_rank = ((page - 1) * PER_PAGE) + 1
    end

    private

    def extract
      items = story_rows.each_slice(3).map { |title, details, spacer| story(title, details, spacer) }
      expected = (@first_rank...(@first_rank + items.size)).to_a
      ranks = items.map { it[:rank] }
      layout_changed!("ranks are not consecutive from #{@first_rank}: #{ranks}") if items.empty? || ranks != expected
      layout_changed!("page has #{items.size} stories") if items.size > PER_PAGE
      return result(:complete, items, "ranks #{ranks.first} to #{ranks.last}, a full page") if items.size == PER_PAGE

      # It may be the last page, or a page cut on the way here. Nothing tells them apart.
      result(:partial, items, "only #{items.size} of #{PER_PAGE} stories, and the page does not say why")
    end

    # Each story takes three table rows. After them come a gap and the "More" link.
    def story_rows
      one(@doc, "#bigbox > td > table > tbody").element_children.take_while { it["class"] != "morespace" }
    end

    def story(title, details, spacer)
      layout_changed!("unexpected row: #{title['class'].inspect}") unless title.classes.include?("athing")
      layout_changed!("story without its closing row") unless spacer&.[]("class") == "spacer"
      id = attribute(title, "id", /\A\d+\z/)[0]
      rank = match(one(title, "span.rank"), /\A(\d+)\.\z/, "rank")[1].to_i
      { rank:, id: id.to_i, **headline(one(title, "td.title > span.titleline")), **metadata(one(details, "td.subtext"), id) }
    end

    def headline(node)
      link, site, *others = content(node)
      layout_changed!("unexpected headline") unless link&.name == "a" && others.empty?
      url = attribute(link, "href", /\S/).string
      { title: match(link, /\A.+\z/, "title")[0], url:, site: site_of(site, url) }
    end

    # External links show their site; links to Hacker News itself do not.
    def site_of(node, url)
      external = url.match?(%r{\Ahttps?://})
      layout_changed!("site label does not agree with #{url}") if external == node.nil?
      node && match(one(node, "span.sitestr"), /\A\S+\z/, "site")[0]
    end

    # Job posts only have an age. Every other story has all the fields, so a
    # story that lost some of them cannot pass as a job post.
    def metadata(node, id)
      age = one(node, "span.age")
      published_at = attribute(age, "title", /\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d/)[0]
      attribute(one(age, "a"), "href", /\Aitem\?id=#{id}\z/)
      return { type: "job", points: nil, author: nil, comments: nil, published_at: } if clean(node.text) == clean(age.text)

      { type: "story", points: points(node, id), author: author(node), comments: comments(node, age, id), published_at: }
    end

    def points(node, id) = match(one(node, "span#score_#{id}"), /\A(\d+) points?\z/, "score")[1].to_i

    # The name is in the text and in the link; both must agree.
    def author(node)
      link = one(node, "a[href^='user?id=']")
      name = match(link, /\A[\w-]+\z/, "author")[0]
      attribute(link, "href", /\Auser\?id=#{name}\z/)
      name
    end

    def comments(node, age, id)
      links = node.css("a[href='item?id=#{id}']").reject { it.parent == age }
      layout_changed!("expected one comments link, found #{links.size}") unless links.one?
      match(links.first, /\A(?:(\d+) comments?|discuss)\z/, "comments")[1].to_i
    end
  end
end
