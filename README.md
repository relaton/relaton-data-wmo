# relaton-data-wmo

Relaton bibliographic records for **World Meteorological Organization (WMO)** documents:
the WMO-No. series (technical regulations and guides), WMO/TD technical documents,
JCOMM technical reports, GAW reports, and WMO-published S-100 product specifications.

Identifier semantics live in [`Pubid::Wmo`](https://github.com/metanorma/pubid)
(pubid#763 and the widening round: volume faces, compound editions, the series heads).

## Sources

- [WMO e-Library](https://library.wmo.int/) (i2s Limb Gallery). OAI-PMH is exposed at
  `https://library.wmo.int/oai` but its harvest verbs (`ListRecords`/`ListIdentifiers`)
  are broken server-side (HTTP 500) and the DC payload is title-only; item pages and
  PDFs sit behind an ALTCHA proof-of-work gate. See the population issue for the
  working strategy (community.wmo.int hub seed + gated walk; vendor contact for the
  OAI fix).
- [WMO Knowledge Hub](https://community.wmo.int/) — ungated edition listings per series.

## Layout

- `data/` — one YAML record per document, Relaton shape, keyed by `Pubid::Wmo` ids.
- `lib/wmo_fetcher/` — the crawler (Sources architecture, as relaton-data-adobe).
- `index-v2.yaml` — the pubid machine index built from `data/` on each crawl.

Workflows (Deploy/Check index/Crawler/keep-alive/api-ingest) are Cimas-synced
from relaton/support.

## Population

The corpus was bootstrapped through the gated e-Library walk: the English
records of the four series (WMO-No., WMO/TD, JCOMM Technical Report, GAW
Report) were enumerated through the `library.wmo.int` search facets — one
facet query per series number — and item pages were read for their structured
metadata (edition, ISBN, page count, authors, PDF link). The site sits behind
an ALTCHA proof-of-work slider, solved once in a headless browser session;
the session cookie is reused and requests are paced (the site rate-limits:
HTTP 429).

Records are keyed by the Pubid::Wmo form of the series number, with the
volume and year-edition faces where the library carries them. A record that
belongs to two series heads (a GAW report that is also a WMO-No. / WMO/TD
document) carries both docidentifiers; the primary id is the series-specific
head.

`crawler.rb` is the ungated daily half: the Knowledge Hub seed (the GAW
reports list and the WMO-No. 8 page), writing only ids `data/` does not carry
yet, then rebuilding `index-v2.yaml` from `data/`.
