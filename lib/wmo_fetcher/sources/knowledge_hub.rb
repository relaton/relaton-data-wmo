# frozen_string_literal: true

require "nokogiri"
require "pubid"

module WmoFetcher
  module Sources
    # The ungated seed source: the WMO Knowledge Hub (community.wmo.int,
    # Drupal) lists editions with years and e-Library links per series —
    # the worked examples are the GAW reports page (a numbered list of
    # GAW Report No. N links) and the WMO-No. 8 page (the latest edition
    # line "(WMO-No. 8), 2021/2018 edition" linked to the e-Library
    # search). This source walks those hub pages and yields entries for
    # every edition link it can parse into a Pubid::Wmo id.
    #
    # The gated full crawl (library.wmo.int item pages, ALTCHA-proofed)
    # and the OAI-PMH vendor fix are tracked in the repo's population
    # issue; this source never hits the gate.
    class KnowledgeHub < WmoFetcher::Sources::Base
      GAW_REPORTS_PAGE =
        "https://community.wmo.int/site/knowledge-hub/programmes-and-initiatives/" \
        "global-atmosphere-watch-gaw-programme/gaw-reports"
      WMO_NO_8_PAGE =
        "https://community.wmo.int/site/knowledge-hub/programmes-and-initiatives/" \
        "instruments-and-methods-of-observation-programme-imop/" \
        "guide-instruments-and-methods-of-observation-wmo-no-8"

      HUB_PAGES = [GAW_REPORTS_PAGE, WMO_NO_8_PAGE].freeze

      # The GAW page numbers its report list ("289. <a …>title</a>"): the
      # number is the paragraph's own text, not the anchor's.
      GAW_NUMBER = /\A\s*(\d+)\./

      # The WMO-No. 8 page states its current edition in the link text
      # "(WMO-No. 8), 2021/2018 edition" (the IMOP page's wording).
      WMO_NO_8_EDITION = /\(WMO-No\.\s*(\d+)\),?\s*(\d{4}(?:\/\d{4})?)\s+edition/

      # Hub page anchor hrefs that point at the e-Library record for an
      # edition. Subclasses/sources refine; the seed pass only records
      # what it can already key on a Pubid::Wmo parse.
      def each_entry
        return enum_for(:each_entry) unless block_given?

        seen = {}
        HUB_PAGES.each do |page|
          doc = Nokogiri::HTML(WmoFetcher::Http.get(page))
          entries_for(page, doc).each do |entry|
            key = entry.id.to_s
            next if seen[key]

            seen[key] = true
            yield entry
          end
        end
      end

      private

      def entries_for(page, doc)
        structured =
          if page == GAW_REPORTS_PAGE
            gaw_entries(doc)
          elsif page == WMO_NO_8_PAGE
            wmo_no_8_entries(doc)
          else
            []
          end
        structured + link_entries(doc)
      end

      # The GAW reports page is a numbered list whose anchor text is only
      # the report title: the GAW Report number is the paragraph prefix.
      def gaw_entries(doc)
        doc.css("p").filter_map do |p|
          anchor = p.at_css("a[href*='library.wmo.int']")
          number = p.text[GAW_NUMBER, 1]
          next unless anchor && number

          id = parse("GAW Report No. #{number}")
          SourceEntry.new(id: id, title: anchor.text.strip,
                          web_url: anchor[:href]) if id
        end
      end

      # The WMO-No. 8 page states the current edition on one line whose
      # link text is "(WMO-No. 8), 2021/2018 edition": the compound
      # edition pair is a Pubid::Wmo face (the widening round).
      def wmo_no_8_entries(doc)
        doc.css("a[href*='library.wmo.int']").filter_map do |a|
          m = WMO_NO_8_EDITION.match(a.text)
          next unless m

          id = parse("WMO-No. #{m[1]}, #{m[2]} edition")
          title = doc.at_css("h1")&.text&.strip
          title = title.sub(/\s*\(WMO-No\.\s*\d+\)\z/, "") if title
          SourceEntry.new(id: id, title: title, web_url: a[:href]) if id
        end
      end

      # Generic fallback: a link is an entry when its text or URL carries a
      # WMO id the grammar reads ("GAW Report No. 234", "WMO-No. 8",
      # "WMO/TD-No. 1551"). Unparseable links are data for the
      # parse-improvement round, not records — the machine index cannot
      # carry them anyway (relaton#604).
      def link_entries(doc)
        doc.css("a[href*='library.wmo.int']").filter_map do |a|
          id = parse_link(a.text, a[:href])
          SourceEntry.new(id: id, title: a.text.strip,
                          web_url: a[:href]) if id
        end
      end

      def parse_link(text, href)
        [text, href].filter_map { |candidate| parse(candidate) }.first
      end

      def parse(text)
        ::Pubid::Wmo.parse(text.to_s)
      rescue StandardError
        nil
      end
    end
  end
end
