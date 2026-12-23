# frozen_string_literal: true

require "minitest/test_task"

Minitest::TestTask.create(:test) { it.test_globs = ["test/**/*_test.rb"] }

desc "Break every saved page in every place and count the silent errors"
task(:bench) { ruby "bench/run.rb" }

task default: :test
