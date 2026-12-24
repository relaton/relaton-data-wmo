# frozen_string_literal: true

require "yaml"
require "date"
require "relaton/index"
require "pubid/wmo"

module WmoFetcher
  # Rebuilds index-v2.yaml from data/*.yaml: one row per record, keyed by
  # the Pubid::Wmo parse of the record's `id`. Any other docidentifier
  # that parses as a Pubid::Wmo id (a GAW report's WMO-No. / WMO/TD
  # number) adds an alias row pointing at the same file, so either series
  # spelling resolves.
  module Indexer
    module_function

    def build(data_dir: "data", index_file: "index-v2.yaml")
      index = Relaton::Index.find_or_create(
        :wmo, file: index_file, pubid_class: ::Pubid::Wmo::Identifier,
      )
      index.remove_all
      base = File.dirname(File.expand_path(index_file))
      Dir[File.join(data_dir, "*.yaml")].sort.each do |path|
        add_record(index, path, base)
      end
      index.save
      index
    end

    def add_record(index, path, base)
      doc = YAML.safe_load_file(path, permitted_classes: [Date, Time], aliases: true)
      rel = File.expand_path(path).delete_prefix("#{base}/")
      primary = parse_docid(doc["id"])
      unless primary
        warn "Skipping #{path}: id `#{doc['id']}` is not a Pubid::Wmo id"
        return
      end

      index.add_or_update(primary, rel)
      Array(doc["docidentifier"]).each do |d|
        content = d.is_a?(Hash) ? d["content"] : d
        next if content.nil? || content.to_s == doc["id"].to_s

        alias_id = parse_docid(content)
        index.add_or_update(alias_id, rel) if alias_id && alias_id.to_s != primary.to_s
      end
    rescue StandardError => e
      warn "Skipping #{path}: #{e.class}: #{e.message}"
    end

    def parse_docid(text)
      ::Pubid::Wmo.parse(text.to_s)
    rescue StandardError
      nil
    end
  end
end
