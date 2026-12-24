# frozen_string_literal: true

require "spec_helper"
require "wmo_fetcher"
require "relaton"
require "tmpdir"
require "yaml"

RSpec.describe WmoFetcher::Indexer do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  before do
    Dir.mkdir(File.join(@dir, "data"))
  end

  def write_record(name, id, extra_docids = [])
    hash = {
      "id" => id,
      "type" => "standard",
      "title" => [{ "content" => "Title", "type" => "main" }],
      "docidentifier" =>
        [{ "content" => id, "type" => "WMO", "primary" => true }] +
        extra_docids.map { |d| { "content" => d, "type" => "WMO" } },
      "ext" => { "doctype" => "report", "flavor" => "wmo" },
    }
    path = File.join(@dir, "data", "#{name}.yaml")
    File.write(path, Relaton::Wmo::Item.from_hash(hash).to_yaml)
  end

  def build_index
    described_class.build(data_dir: File.join(@dir, "data"),
                          index_file: File.join(@dir, "index-v2.yaml"))
    YAML.safe_load(File.read(File.join(@dir, "index-v2.yaml")),
                   permitted_classes: [Symbol])
  end

  it "indexes each record by the Pubid::Wmo parse of its id" do
    write_record("wmo-8", "WMO-No. 8")
    rows = build_index
    expect(rows.length).to eq(1)
    expect(rows.first[:id]).to eq("_type" => "pubid:wmo:publication",
                                  "number" => "8")
    expect(rows.first[:file]).to eq("data/wmo-8.yaml")
  end

  it "adds an alias row for another docidentifier that parses as a Pubid::Wmo id" do
    write_record("gaw-289", "GAW Report No. 289", ["WMO/TD-No. 9999"])
    write_record("wmo-8", "WMO-No. 8")
    rows = build_index
    expect(rows.length).to eq(3)
    alias_row = rows.find { |r| r[:id]["series"] == "TD" }
    expect(alias_row[:id]["number"]).to eq("9999")
    expect(alias_row[:file]).to eq("data/gaw-289.yaml")
  end
end
