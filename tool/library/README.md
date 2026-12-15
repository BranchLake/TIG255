# Library package builder

Builds the bundled library package (`assets/library/`) from the official source
PDFs listed in `sources.json`. The app reads the package offline. It is the
source of truth for guide steps, citations and search (README sections 3 and 8).

```
tool/library/
├─ sources.json        sources, editions, per-source extraction/parsing config, library version
├─ build.py            the build (CLI)
├─ requirements.txt    pinned Python dependencies
├─ libbuild/           source-agnostic pipeline
│  ├─ extract.py       PDF text (PDFium), header/footer removal, hyphenation, symbol fonts
│  ├─ parsers/         section parsers: numbered (TOC-guided), headings (listed), pages (fallback)
│  ├─ chunking.py      passage-sized chunks per section
│  ├─ figures.py       figure/table captions and image crops
│  ├─ sources.py       config loading, file lookup, download, sha256 check
│  └─ package.py       SQLite schema and writer
└─ tests/              pytest: unit tests + checks on the built package
```

## Rebuild

Requires Python 3.11 or later (its `sqlite3` must have FTS5, as the python.org build has).
Every dependency is a binary wheel in a local venv, so nothing is installed system-wide.

```sh
python3.11 -m venv tool/library/.venv
tool/library/.venv/bin/pip install --only-binary=:all: -r tool/library/requirements.txt
tool/library/.venv/bin/python -I tool/library/build.py --build-date 2026-12-14
tool/library/.venv/bin/python -I -m pytest -p no:cacheprovider tool/library/tests
```

- Run Python with `-I` (isolated mode): the PDFs are untrusted input, and `-I` keeps
  the current directory and environment out of the import path.
- `--build-date` (or `SOURCE_DATE_EPOCH`) fixes the build date in the manifest.
  Without it the build uses today's date (UTC).
- `--source-dir DIR` looks for source files by name in `DIR`. `--out DIR` writes the
  package somewhere other than `assets/library/`.
- The build writes `assets/library/library.sqlite`, `assets/library/manifest.json` and
  `assets/library/figures/*`. It replaces the `figures/` folder.
- Warnings (for example a figure whose graphic could not be cropped) go to stderr.
  The build still succeeds.

Dependencies and licences: `pypdfium2` (Apache-2.0 or BSD-3-Clause; bundles PDFium,
BSD-3-Clause/Apache-2.0), `pillow` (MIT-CMU), `pytest` (MIT, tests only). PyMuPDF
(AGPL) is not used.

## Sources and editions

`sources.json` holds:

- `library.version`: the library version (see below).
- `editions`: the rule sets the guide can follow. Each one has an id, a title, an issue,
  a shelter type and a construction-year range. The current edition is `SR15`
  (type 3, built 1992 or later, per SK 16 kap. 1 and 2:3).
- `sources`: one entry per document. A source with `"edition": "<id>"` *is* that edition
  (role `edition`). A source with `"edition": null` is a supporting source (role
  `supporting`) and applies across editions. A later package can hold several editions,
  each with its own source.

Source files are found in this order: `local_path` (relative to the repo root), then
`--source-dir/<file name>`, then the download cache `tool/library/.cache/<id>.pdf`,
and finally a download from `url` into the cache. The cache is git-ignored. The sha256
is always checked, and a mismatch stops the build. A source can be a local file with
no `url`.

The current sources live in `officielladokument/` (owned by the user, never modified
by the build). The app bundles them from there, so a citation can open the original
PDF: each source's `asset_path` is in the manifest.

| id | document | role | ids |
|---|---|---|---|
| `SR15` | Skyddsrum SR 15 – Handbok, revision 2022-02-04 | edition SR15 | `SR15:<number>` |
| `SK16` | Skyddsrumskontroll SK 16 – Handbok (MSB901) | supporting | `SK16:<number>` |
| `MCF0197` | Till dig som äger och ska underhålla ett skyddsrum (MCF0197, Oct 2026) | supporting | `MCF0197:<slug>` |
| `OKK` | Om krisen eller kriget kommer (MSB2398, Nov 2024) | supporting | `OKK:<slug>` |
| `MCFU` | Utrustning för skyddsrum, saved web page from mcf.se (`type: "html"`, reviewed 2 Sep 2026) | supporting | `MCFU:<slug>`, images `MCFU:bild-<file>` |

## HTML (web page) sources

A source with `"type": "html"` is a saved web page (`libbuild/html_source.py`, stdlib
`html.parser`, nothing from the page is executed). Only the main content is kept (from
`start_marker` to before `end_marker`). Sections: the intro, one per accordion title, one per
h2/h3 inside it (ids are slugs of the titles, e.g. `MCFU:fast-luftsluss`). Images are
downloaded once from mcf.se into `tool/library/.cache/html/` (https only, 30 s timeout),
re-encoded as JPEG (this drops EXIF/GPS) and linked to their section; `alt` is the caption.
A web source has no pages (all page columns are 0), no `asset_path` (the .htm is not used by
the app) and `sources.kind = 'web'` (additive column; `'pdf'` otherwise). Figure label: `Bild N`.

## Id scheme

Ids are `<prefix>:<key>`. The prefix is the source id (or `id_prefix`). Ids are stable:
they come from the document's own numbering, or from keys written in `sources.json`.
They never come from position or from extracted text that could change.

- **Numbered documents** (`numbered` parser): the printed section number.
  `SR15:7:41`, `SR15:9:31a`, appendices `SR15:A`, `SR15:C:1`; `SK16:2:3`.
  The SK 16 checkpoint groups inside 4:14 ("03. Skyddsdörr") are `SK16:4:14:03`.
- **Unnumbered documents** (`headings` parser): a slug key per heading, listed in
  `sources.json`. A sub-section's key repeats its parent's key, joined with `:`,
  e.g. `MCF0197:iordningstallande:vattenkarl`. Single bullets or paragraphs that must
  be citable on their own (each readying step in MCF0197 pp. 14–15) are sections
  too, with `starts_with`.
- **Fallback** (`pages` parser): one section per PDF page, `<prefix>:s<page>`.
- **Chunks**: `<section id>#<n>`, n = 1, 2, … within the section.
- **Figures/tables**: `<prefix>:fig<number>` and `<prefix>:tab<number>` with the printed
  number (`SR15:fig7:43a`, `SR15:tab7:41a`, `SK16:fig03.1a`). Explicitly listed images
  in unnumbered documents use their key (`MCF0197:bild-s8`). Labels are kept as printed,
  including the source's own misprints (SR 15 labels the 6:32 table "Tabell 3:32a",
  so its id is `SR15:tab3:32a`; its section is SR15:6:32).

MCF0197 readying steps (pp. 14–15), all children of `MCF0197:iordningstallande`:
`tomning`, `fredsinredning`, `in-och-utrymningsvagar`, `skyddsrumsdorrar`,
`montera-utrustning`, `elcentral`, `vattenkarl`, `golvbrunn`, `toalettutrymmen`,
`ritning`, `tathet`, `avbrott`, `tips`.

## Package schema (schema_version 1)

All text is Swedish, stored as extracted: verbatim, with the PDF's line breaks.
Running headers, footers and page numbers are removed, hyphenation at line ends is
joined ("befolk-/ningen" becomes "befolkningen"; "gas-/och" becomes "gas- och"), and
Symbol-font glyphs are mapped (°, ≤, ≥, φ, parentheses, …); other private-use glyphs
(U+F000–U+F0FF, e.g. the Wingdings checkbox U+F06F) are dropped. Tables come out as text lines in PDF
reading order, so table rows can be split.

Pages: `page*` columns are the **PDF page index** (1-based), for opening the bundled
PDF. `page_label*` is the printed page number when it differs (SK 16: PDF page 5 is
printed page 3), otherwise NULL.

| table | columns |
|---|---|
| `manifest` | `key` TEXT PK, `value` TEXT (JSON). Keys: `library_version`, `schema_version`, `build_date`, `language`, `editions`, `sources`, `fts_tokenizer`, `counts`, `vectors`. `manifest.json` holds the same object. |
| `editions` | `id` PK, `title`, `issue`, `year`, `shelter_type`, `construction_year_from`, `construction_year_to` (NULL = open-ended), `basis` |
| `sources` | `id` PK, `title`, `publisher`, `publication_number`, `issue`, `year`, `role` ('edition' or 'supporting'), `edition_id` → editions, `url`, `asset_path` (repo-relative bundled PDF), `sha256`, `page_count`, `id_prefix`, `id_scheme` |
| `sections` | `id` PK, `source_id` → sources, `number` (printed number or NULL), `title`, `level` (1 = top), `parent_id` → sections, `ordinal` (document order across the library), `page_start`, `page_end`, `page_label_start`, `page_label_end`, `text` (the section's own text without its heading and without sub-sections) |
| `chunks` | `seq` INTEGER PK (= rowid in `chunks_fts`), `id` UNIQUE, `section_id` → sections, `ordinal`, `page_start`, `page_end`, `page_label_start`, `page_label_end`, `text` (a run of whole lines of the section text, about 900 characters, never across sections) |
| `figures` | `id` PK, `source_id`, `section_id` → sections, `kind` ('figure' or 'table'), `number`, `label` (as printed), `caption` (verbatim, or NULL), `page`, `page_label`, `image_path` (relative to `assets/library/`, or NULL), `image_width`, `image_height` |
| `chunks_fts` | FTS5 over (`text`, `section_id`, `section_title`); rowid = `chunks.seq` |
| `figures_fts` | FTS5 over (`label`, `caption`, `section_title`); rowid = `figures.rowid` |
| `chunk_vectors` | **empty**, reserved for Issue #5: `chunk_seq` PK → chunks.seq, `model`, `dim`, `embedding` BLOB (little-endian float32[dim], L2-normalised) |
| `figure_vectors` | **empty**, reserved for Issue #9: `figure_id` PK → figures.id, `model`, `dim`, `embedding` (same layout) |

### Keyword search (FTS5)

The tokenizer is `unicode61 remove_diacritics 0`. It is stored in the .sqlite file,
so the app gets exactly this.

- å, ä and ö are distinct letters: `far` does not match `får`, and `dorrar` does not
  match `dörrar`.
- `:` separates tokens, so `7:41` is indexed as the adjacent tokens `7 41`. **Quote user
  input as a phrase**: `"7:41"` matches section number 7:41 (not 7:4 and not table
  7:41a), and `"SR15:7:41"` matches the chunks of that section through the
  `section_id` column. Unquoted, `7:41` is a syntax error in FTS5 ("no such column: 7").
- `section_id` holds ASCII slugs (`…:vattenkarl`), so a query can hit a section
  through its id. Restrict to the text with `text : <query>` when that matters.
- Suggested ranking: `ORDER BY bm25(chunks_fts, 1.0, 10.0, 3.0)`, so a hit in the
  section id or title outranks a cross-reference in running text.

### Figures

Figure images are cropped from the rendered page: the graphics next to the caption
("above" for SR 15, "below" for SK 16), clipped at the next caption or full-width text.
Line drawings are 32-colour PNGs; crops that contain raster images are JPEGs. Pillow
writes no EXIF. Tables (`kind = 'table'`) have no image, since their text is in the
chunks. A figure whose graphic could not be found keeps its caption and page, with
`image_path` NULL (currently SK16:fig18.2).

Captions that wrap onto more lines are read from the page layout: the rows below the
first caption line that start at the caption text's left edge (SR 15's hanging indent).
The layout reading replaces the text reading only when both start the same; otherwise the
build warns and keeps the text reading, which adds continuation lines that start with a
lower-case letter or digit and stops at a heading or another caption.

When the heuristics crop a figure wrongly, fix that one figure in `sources.json`:
`figures.overrides: {"<key>": {"gap_pt": 70}}` lets the crop grow across a wider gap
(SK16:fig09.4a-b), and `"bbox_pt": [left, bottom, right, top]` (PDF points, origin at
the bottom left) sets the crop outright. `bbox_pt` also works on `explicit` figures
(OKK:bild-s20).

## Version scheme

`library.version` in `sources.json` is `YYYY.MM.N`: the year and month the content was
frozen, plus a counter for further content changes in that month (`2026.12.0`,
`2026.12.1`, …). Bump it by hand whenever sources, config or extraction change the
package content. It is not derived from the build date, so a rebuild of the same
content keeps the same version. `schema_version` (an integer) changes only when the
tables change. Every answer and QR handover is stamped with `library_version`.

## Adding a new source

1. Put the PDF in the repo (e.g. `officielladokument/`) or note its URL.
   Run `shasum -a 256 <file>`.
2. Add an entry to `sources` in `sources.json`: `id`, `title`, `publisher`, `year`,
   `edition` (an edition id, or `null` for a supporting source), `local_path` and/or
   `url`, and `sha256`. If it is a new edition, add it to `editions` too.
3. Set `extract`: `pages` (body page range), `skip_pages`, and `margins_pt` that cover
   the running header and footer (render a page and check where they sit), and
   `drop_lines` for leftovers.
4. Pick a parser:
   - `numbered` for documents with numbered sections and a table of contents:
     `toc.pages`, `toc_patterns` (regex with groups `number`, `title`, `page`),
     `toc_page_offset`, `levels` (`digits` for SR style, `colon` for SK style),
     and optional `subsections`.
   - `headings` for brochures and manuals: list each section's `key`, `page` and
     `title` (or `starts_with`), in document order.
   - `pages` (no config) to get the source in quickly, one section per page.
5. Optional: `page_labels` (`offset`, `from`) when printed page numbers differ from the
   PDF index, and `figures` (`captions` patterns, `explicit` images, `stop_text`, `overrides`).
6. Bump `library.version`, rebuild, run the tests, and add a test for a key section.
   Add the file's folder to the app's assets if it is new.

New layouts that none of the parsers handle get a new module in `libbuild/parsers/`,
registered in `parsers/__init__.py`. The core pipeline does not change.
