# frozen_string_literal: true

require "yaml"
require "date"
require "set"
require "relaton/wmo"

module WmoFetcher
  # The Knowledge Hub seed pass. It creates a minimal record for every
  # hub entry whose Pubid::Wmo id data/ does not carry yet — an existing
  # record (the e-Library walk's fuller metadata) is never overwritten.
  #
  # Writes through the Relaton::Wmo::Item model so the records round-trip
  # through the flavor (check_data.rb) like every other record.
  module Seed
    DOCTYPES = {
      "GAW" => "report",
      "JCOMM" => "technical-report",
      "TD" => "technical-document",
    }.freeze

    module_function

    def run(data_dir: "data", entries: Sources::KnowledgeHub.new.each_entry)
      ids = existing_ids(data_dir)
      written = 0
      entries.each do |entry|
        next if ids.include?(entry.id.to_s)

        write(data_dir, entry)
        written += 1
      end
      written
    end

    def existing_ids(data_dir)
      Dir[File.join(data_dir, "*.yaml")].filter_map do |f|
        YAML.safe_load_file(f, permitted_classes: [Date, Time], aliases: true)["id"]
      rescue StandardError
        nil
      end.to_set
    end

    def write(data_dir, entry)
      id = entry.id
      path = File.join(data_dir, "#{file_stem(id)}.yaml")
      File.write(path, record(entry), encoding: "UTF-8")
      path
    end

    def file_stem(id)
      id.to_slug.tr(".", "-")
    end

    def record(entry)
      id = entry.id
      hash = {
        "id" => id.to_s,
        "type" => "standard",
        "title" => [{ "content" => entry.title.to_s, "type" => "main" }],
        "source" => [website(entry.web_url)],
        "docidentifier" => [{ "content" => id.to_s, "type" => "WMO", "primary" => true }],
        "ext" => {
          "doctype" => DOCTYPES.fetch(id.series.to_s, "technical-regulations"),
          "flavor" => "wmo",
          "webpage" => entry.web_url,
        },
      }
      Relaton::Wmo::Item.from_hash(hash).to_yaml
    end

    def website(url)
      h = { "type" => "website" }
      h["content"] = url if url
      h
    end
  end
end
