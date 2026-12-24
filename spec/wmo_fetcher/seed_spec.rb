# frozen_string_literal: true

require "spec_helper"
require "wmo_fetcher"
require "relaton"
require "tmpdir"
require "yaml"

RSpec.describe WmoFetcher::Seed do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  def entry(id, title = "A title", url = "https://library.wmo.int/records/item/1-x")
    WmoFetcher::SourceEntry.new(id: Pubid::Wmo.parse(id), title: title,
                                web_url: url)
  end

  it "writes a minimal Relaton record for an entry data/ does not carry" do
    written = described_class.run(data_dir: @dir,
                                  entries: [entry("GAW Report No. 289")])
    expect(written).to eq(1)

    path = File.join(@dir, "wmo-gaw-289.yaml")
    expect(File.exist?(path)).to be(true)
    doc = YAML.safe_load(File.read(path))
    expect(doc["id"]).to eq("GAW Report No. 289")
    expect(doc["docidentifier"].first["content"]).to eq("GAW Report No. 289")
    expect(doc["ext"]["doctype"]).to eq("report")
    expect(doc["ext"]["flavor"]).to eq("wmo")
    expect(Relaton::Wmo::Item.from_yaml(File.read(path))).to be_a(Relaton::Wmo::ItemData)
  end

  it "never overwrites a record that already exists for the id" do
    hash = {
      "id" => "WMO-No. 8",
      "type" => "standard",
      "title" => [{ "content" => "Walk-crawled title", "type" => "main" }],
      "docidentifier" => [{ "content" => "WMO-No. 8", "type" => "WMO", "primary" => true }],
      "ext" => { "doctype" => "technical-regulations", "flavor" => "wmo" },
    }
    File.write(File.join(@dir, "wmo-8.yaml"),
               Relaton::Wmo::Item.from_hash(hash).to_yaml)

    written = described_class.run(data_dir: @dir,
                                  entries: [entry("WMO-No. 8")])
    expect(written).to eq(0)
    doc = YAML.safe_load(File.read(File.join(@dir, "wmo-8.yaml")))
    expect(doc["title"].first["content"]).to eq("Walk-crawled title")
  end
end
