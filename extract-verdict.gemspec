# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "extract-verdict"
  spec.version = "0.2.0"
  spec.summary = "HTML extraction that says whether the result can be trusted"
  spec.authors = ["Paulo Henrique de Souza Gomes"]
  spec.homepage = "https://github.com/Pauloh7/extract-verdict"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.4"
  spec.files = Dir["lib/**/*.rb", "exe/*", "README.md", "LICENSE"]
  spec.bindir = "exe"
  spec.executables = ["extract-verdict"]
  spec.metadata = { "rubygems_mfa_required" => "true" }

  spec.add_dependency "nokogiri", "~> 1.19"
end
