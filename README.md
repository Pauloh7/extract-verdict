# extract-verdict

**English** | [Português](README.pt-BR.md)

A small Ruby library that turns search-like pages into JSON and says whether the list can be trusted.

Most scrapers fail in silence. The site changes a class name, and the scraper keeps returning a list, only shorter or with a field missing. Here every extraction ends with a verdict:

| Verdict | Meaning |
|---|---|
| `complete` | The page itself confirms that every item was read |
| `empty` | The site said, in its own words, that there are no results |
| `partial` | The items are valid, but the list is cut or cannot be proved whole |
| `refused` | The site answered with an error message, which is not the same as no results |
| `layout_changed` | The page does not have the expected structure, so no items are returned |

## Does it work?

[`bench/run.rb`](bench/run.rb) takes 8 saved pages and breaks them in one place at a time: it deletes, renames, moves, duplicates or empties each element, and cuts the download at each 1% of the page. Then it counts the **silent errors**: different data delivered with no warning.

| | Changes | Silent errors |
|---|---|---|
| extract-verdict | 9,669 | **1** |
| A usual scraper for the same pages ([`bench/naive.rb`](bench/naive.rb)) | 9,669 | 4,799 |

I wrote both scrapers, so read the second row as an illustration of the usual style, not as a benchmark of other libraries.

The one silent error has no fix: if the site's warning that "some results might have been suppressed" disappears from the page, nothing else there shows that the list was cut.

A strict scraper can also fail the other way, by rejecting good pages. Real searches showed three structures that my first saved pages did not have, and I added them. After that, 31 searches with new words, on December 22, 2026, had no false alarm.

## How it proves the list is complete

| Source | Proof |
|---|---|
| [Debian package search](https://packages.debian.org/) | The page declares how many packages it found, and the count must match |
| [Hacker News](https://news.ycombinator.com/) | The page has no total, but it numbers the stories: the ranks must be exactly the 30 of that page |

The other rules are the same for every source:

- **One match or an error.** Two matches for a field are as wrong as none.
- **Nothing unknown is skipped.** An element that is not in the expected structure ends the extraction.
- **Two places must agree.** When the page repeats a value, such as a name in the text and in the link, both are compared.
- **"No results" needs the site's own message.** It is never concluded because nothing was found.
- **Bugs are not verdicts.** Only an unexpected page becomes `layout_changed`; an error in the code is raised.

## Using it

Requires Ruby 3.4 or newer.

```bash
git clone https://github.com/Pauloh7/extract-verdict.git
cd extract-verdict
bundle install
bundle exec ruby exe/extract-verdict debian nokogiri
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

To add a source, create a subclass of [`Extractor`](lib/extract_verdict/extractor.rb) and implement `extract`.

## Tests

```bash
bundle exec rake        # tests
bundle exec rake bench  # the 9,669 changes, about 40 seconds on 12 cores
```

RuboCop is optional, because on Windows it needs a compiler: `bundle config set --local with lint`, `bundle install` and `bundle exec rubocop`.

## Limits

- It notices changes in structure. If the site publishes a wrong value in the right place, it is returned as it is.
- Debian: only searches by package name in a single suite. With several suites the page does not say how many entries each package should have, so there is nothing to check against.
- Hacker News: a page with fewer than 30 stories is always `partial`, because the last page and a cut page look the same. The rule for job posts was tested on an edited page, since none of the saved pages had one.
- It reads one page per call and does not crawl. Both sites allow these pages in their `robots.txt`; Hacker News asks for 30 seconds between requests.

The saved Hacker News page had its user names replaced.

## License

[MIT](LICENSE)
