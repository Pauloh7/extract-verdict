# frozen_string_literal: true

source "https://rubygems.org"

gemspec

gem "minitest"
gem "rake"

# Optional: on Windows its json dependency needs a compiler.
group :lint, optional: true do
  gem "rubocop", require: false
end
