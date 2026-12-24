# frozen_string_literal: true

# The daily crawl. relaton/support's shared crawler.yml runs
# `bundle exec ruby crawler.rb`, then zips every changed index*.yaml and
# commits data/ with the yaml and zip. Nothing is zipped here.
#
# The daily crawl is the ungated half of the population strategy: the
# Knowledge Hub seed (the GAW reports list, the WMO-No. 8 page) fills any
# record data/ does not carry yet, then index-v2 is rebuilt from data/.
# The full e-Library walk (library.wmo.int, ALTCHA-gated) was the
# one-time bootstrap that populated the corpus.
require "bundler/setup"
require_relative "lib/wmo_fetcher"
require "relaton"
require "relaton/wmo" if File.exist?("lib/relaton/wmo")

WmoFetcher::Seed.run
WmoFetcher::Indexer.build
