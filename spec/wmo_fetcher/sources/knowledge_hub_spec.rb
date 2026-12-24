# frozen_string_literal: true

require "spec_helper"
require "wmo_fetcher"
require "pubid"
require "nokogiri"

RSpec.describe WmoFetcher::Sources::KnowledgeHub do
  let(:hub_html) do
    <<~HTML
      <html><body>
        <a href="https://library.wmo.int/records/item/58491-gaw-report-no-234">GAW Report No. 234</a>
        <a href="https://library.wmo.int/records/item/68660-guide">Guide to Instruments and Methods</a>
        <a href="https://library.wmo.int/records/item/1000-unrelated">WMO Annual Report</a>
      </body></html>
    HTML
  end

  context "with a generic link list" do
    before do
      allow(WmoFetcher::Http).to receive(:get).and_return(hub_html)
    end

    it "yields entries whose links parse as Pubid::Wmo ids" do
      entries = described_class.new.each_entry.to_a
      expect(entries.length).to eq(1)
      expect(entries.first.id.to_s).to eq("GAW Report No. 234")
    end
  end

  context "with the worked-example hub pages" do
    let(:gaw_page) do
      <<~HTML
        <html><body>
          <h1>GAW Reports</h1>
          <p>289.&nbsp;<a href="https://library.wmo.int/records/item/68586-gaw-289">System and Performance Audit</a></p>
          <p>288. <a href="https://library.wmo.int/records/item/68689-gaw-288">Another report</a></p>
          <p>Not a numbered entry <a href="https://library.wmo.int/records/item/1-x">x</a></p>
        </body></html>
      HTML
    end

    let(:wmo_no_8_page) do
      <<~HTML
        <html><body>
          <h1>Guide to Instruments and Methods of Observation (WMO-No. 8)</h1>
          <p>
            <a href="https://library.wmo.int/records?refine[WMO_number][]=8">
              <strong>GUIDE TO INSTRUMENTS AND METHODS OF OBSERVATION</strong></a><br>
            <a href="https://library.wmo.int/records?refine[WMO_number][]=8">
              <strong>(WMO-No. 8), 2021/2018 edition</strong></a>
          </p>
        </body></html>
      HTML
    end

    before do
      stub_request(:get, described_class::GAW_REPORTS_PAGE)
        .to_return(status: 200, body: gaw_page)
      stub_request(:get, described_class::WMO_NO_8_PAGE)
        .to_return(status: 200, body: wmo_no_8_page)
    end

    it "reads the numbered GAW reports list into GAW Report ids" do
      entries = described_class.new.each_entry.to_a
      gaw = entries.select { |e| e.id.to_s.start_with?("GAW Report") }
      expect(gaw.map { |e| e.id.to_s }).to eq ["GAW Report No. 289", "GAW Report No. 288"]
      expect(gaw.first.title).to eq "System and Performance Audit"
      expect(gaw.first.web_url).to include "68586"
    end

    it "reads the WMO-No. 8 current edition from the edition line" do
      entries = described_class.new.each_entry.to_a
      entry = entries.find { |e| e.id.to_s == "WMO-No. 8, 2021/2018 edition" }
      expect(entry).not_to be_nil
      expect(entry.title).to eq "Guide to Instruments and Methods of Observation"
      expect(entry.web_url).to include "WMO_number"
    end
  end
end
