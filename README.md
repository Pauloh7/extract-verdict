# extract-verdict

**English** | [Português](README.pt-BR.md)

A small Ruby library that turns search-like pages into JSON and says whether the list can be trusted.

Most scrapers fail in silence. The site changes a class name, and the scraper keeps returning a list, only shorter or with a field missing. Here every extraction ends with a verdict:

| Verdict | Meaning |
|---|---|
| `complete` | The page itself confirms that every item was read |
| `empty` | The site said, in its own words, that there are no results |
| `partial` | The items are valid, but the list is cut or cannot be proved whole |
| `query_changed` | The items are valid, but the site searched for something else |
| `refused` | The site answered with an error message, which is not the same as no results |
| `layout_changed` | The page does not have the expected structure, so no items are returned |

Suppose Hacker News gives the score a new tag, and both scrapers read the page before and after ([`bench/example.rb`](bench/example.rb)):

```text
before the change
  usual scraper    30 stories, points: 808, 279, 330, 1210...
  extract-verdict  complete: ranks 1 to 30, a full page
after the change
  usual scraper    30 stories, points: 0, 0, 0, 0...
  extract-verdict  layout_changed: expected one span#score_51012156, found 0
```

The usual scraper still returns 30 stories. Nothing fails, and every score is wrong.

## Does it work?

[`bench/run.rb`](bench/run.rb) takes 14 saved pages and breaks them in one place at a time: it deletes, renames, moves, duplicates or empties each element, and cuts the download at each 1% of the page. Then it counts the **silent errors**: different data delivered with no warning.

| Silent errors | Changes | extract-verdict | A usual scraper ([`bench/naive.rb`](bench/naive.rb)) |
|---|---|---|---|
| Debian and Hacker News | 9,669 | **1** | 4,799 |
| PubMed | 11,360 | **178** | 2,304 |

I wrote both scrapers, so read the last column as an illustration of the usual style, not as a benchmark of other libraries.

The errors that remain are in places where the page has nothing to compare with:

- **175 in PubMed titles.** PubMed puts each word you searched for in its own tag inside the title. The title appears only once, so if one of those tags vanishes or moves, nothing else on the page tells.
- **4 in notes that vanish whole**, such as "some results might have been suppressed" or "the following term was not found".

A strict scraper can also fail the other way, by rejecting good pages. Real searches kept showing structures that my saved pages did not have, and I added them until new searches stopped finding any. The last rounds had no false alarm: 31 searches on Debian and 50 on PubMed, on December 22 and 23, 2026.

## How it proves the list is complete

| Source | Proof |
|---|---|
| [Debian package search](https://packages.debian.org/) | The page declares how many packages it found, and the count must match |
| [PubMed](https://pubmed.ncbi.nlm.nih.gov/) | The page declares the total and lists the ids it shows, and the positions must be exactly the ones of that page |
| [Hacker News](https://news.ycombinator.com/) | The page has no total, but it numbers the stories: the ranks must be exactly the 30 of that page |

The other rules are the same for every source:

- **One match or an error.** Two matches for a field are as wrong as none.
- **Nothing unknown is skipped.** An element that is not in the expected structure ends the extraction.
- **Two places must agree.** When the page repeats a value, such as a name in the text and in the link, both are compared.
- **"No results" needs the site's own message.** It is never concluded because nothing was found.
- **The answer must be for the question.** PubMed corrects spelling and drops unknown words by itself. Search for "diabetis melitus treatment" and it returns 406,738 results for "diabetes mellitus treatment", so the verdict is `query_changed`.
- **Bugs are not verdicts.** Only an unexpected page becomes `layout_changed`; an error in the code is raised.

## Using it

Requires Ruby 3.4 or newer.

```bash
git clone https://github.com/Pauloh7/extract-verdict.git
cd extract-verdict
bundle install
bundle exec ruby exe/extract-verdict debian nokogiri
bundle exec ruby exe/extract-verdict pubmed "web scraping" --page 2
bundle exec ruby exe/extract-verdict hacker-news
```

```json
{
  "verdict": "refused",
  "items": [],
  "reason": "Your keyword was too generic.Please consider using a longer keyword or more keywords."
}
```

The exit code follows the verdict, so a script can stop on anything that is not `complete` or `empty`.

As a library:

```ruby
require "extract_verdict"

result = ExtractVerdict::DebianPackages.call(html, query: "nokogiri")
result.verdict # => :complete
result.items   # => [{ name: "ruby-nokogiri", suite: "trixie", ... }, ...]
result.reason  # => "read all 2 declared packages"
```

To add a source, create a subclass of [`Extractor`](lib/extract_verdict/extractor.rb), implement `extract`, and list it in [`Sources`](lib/extract_verdict/sources.rb).

## When a site changes

1. **It is noticed.** Every day, [a workflow](.github/workflows/daily-check.yml) makes 7 real searches with known answers, "no results" and error messages included. If one of them changes, it opens an issue with the reason.
2. **The page is kept.** The page that failed is attached to the run. On your computer, `--save-failed DIR` does the same.
3. **It becomes a test.** Read the saved page with `--file`, correct the extractor, and move the page to `test/fixtures`.

A page that could not be downloaded fails the run, but opens no issue, because it says nothing about the layout.

## Tests

```bash
bundle exec rake        # tests
bundle exec rake bench  # the 21,029 changes, about 2 minutes on 12 cores
```

RuboCop is optional, because on Windows it needs a compiler: `bundle config set --local with lint`, `bundle install` and `bundle exec rubocop`.

## Limits

- It notices changes in structure. If the site publishes a wrong value in the right place, it is returned as it is.
- Debian: only searches by package name in a single suite. With several suites the page does not say how many entries each package should have, so there is nothing to check against.
- Hacker News: a page with fewer than 30 stories is always `partial`, because the last page and a cut page look the same. The rule for job posts was tested on an edited page, since none of the saved pages had one.
- PubMed: a search with a single result is redirected to the article, which is another kind of page, so it ends as a download error. For large volumes, use the [official API](https://www.ncbi.nlm.nih.gov/books/NBK25501/).
- It reads one page per call and does not crawl. The three sites allow these pages in their `robots.txt`; Hacker News asks for 30 seconds between requests, and PubMed for 1.

The saved Hacker News page had its user names replaced. The PubMed pages were reduced to the search box and the results, without the excerpts of the abstracts.

## License

[MIT](LICENSE)
