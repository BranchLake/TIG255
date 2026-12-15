"""SQLite package schema and writer. See tool/library/README.md for the schema."""

from __future__ import annotations

import json
import sqlite3
from pathlib import Path

SCHEMA_VERSION = 1

# unicode61 without diacritic folding: å, ä and ö are distinct letters in
# Swedish ("får" and "far" must not match). ':' is a separator, so "7:41"
# is indexed as the adjacent tokens "7" "41"; query it as the phrase
# "7:41" (in double quotes) to match exactly that number. Unquoted, FTS5
# reads 7:41 as column:term and fails ("no such column: 7").
FTS_TOKENIZER = "unicode61 remove_diacritics 0"

DDL = f"""
CREATE TABLE manifest (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL              -- JSON
);
CREATE TABLE editions (
  id                     TEXT PRIMARY KEY,
  title                  TEXT NOT NULL,
  issue                  TEXT,
  year                   INTEGER,
  shelter_type           TEXT,
  construction_year_from INTEGER,
  construction_year_to   INTEGER,  -- NULL = open-ended
  basis                  TEXT
);
CREATE TABLE sources (
  id                 TEXT PRIMARY KEY,
  title              TEXT NOT NULL,
  publisher          TEXT NOT NULL,
  publication_number TEXT,
  issue              TEXT,
  year               INTEGER NOT NULL,
  role               TEXT NOT NULL CHECK (role IN ('edition', 'supporting')),
  edition_id         TEXT REFERENCES editions(id),
  url                TEXT,
  asset_path         TEXT,
  sha256             TEXT NOT NULL,
  page_count         INTEGER NOT NULL,
  id_prefix          TEXT NOT NULL,
  id_scheme          TEXT,
  kind               TEXT NOT NULL DEFAULT 'pdf' CHECK (kind IN ('pdf', 'web'))
);
CREATE TABLE sections (
  id               TEXT PRIMARY KEY,   -- e.g. 'SR15:7:41'
  source_id        TEXT NOT NULL REFERENCES sources(id),
  number           TEXT,               -- printed number, e.g. '7:41'; NULL if none
  title            TEXT NOT NULL,
  level            INTEGER NOT NULL,
  parent_id        TEXT REFERENCES sections(id),
  ordinal          INTEGER NOT NULL,   -- document order across the library
  page_start       INTEGER NOT NULL,   -- PDF page index, 1-based
  page_end         INTEGER NOT NULL,
  page_label_start TEXT,               -- printed page label; NULL if same as index
  page_label_end   TEXT,
  text             TEXT NOT NULL       -- verbatim, without the heading line
);
CREATE INDEX sections_source ON sections(source_id, ordinal);
CREATE INDEX sections_parent ON sections(parent_id);
CREATE TABLE chunks (
  seq              INTEGER PRIMARY KEY, -- rowid; also the rowid in chunks_fts
  id               TEXT NOT NULL UNIQUE, -- '<section id>#<ordinal>'
  section_id       TEXT NOT NULL REFERENCES sections(id),
  ordinal          INTEGER NOT NULL,
  page_start       INTEGER NOT NULL,
  page_end         INTEGER NOT NULL,
  page_label_start TEXT,
  page_label_end   TEXT,
  text             TEXT NOT NULL
);
CREATE INDEX chunks_section ON chunks(section_id, ordinal);
CREATE TABLE figures (
  id           TEXT PRIMARY KEY,       -- e.g. 'SR15:fig7:43a', 'SR15:tab7:41a'
  source_id    TEXT NOT NULL REFERENCES sources(id),
  section_id   TEXT NOT NULL REFERENCES sections(id),
  kind         TEXT NOT NULL CHECK (kind IN ('figure', 'table')),
  number       TEXT,
  label        TEXT,                   -- as printed, e.g. 'Figur 7:43a'
  caption      TEXT,                   -- verbatim caption text; NULL if none
  page         INTEGER NOT NULL,
  page_label   TEXT,
  image_path   TEXT,                   -- relative to assets/library/, or NULL
  image_width  INTEGER,
  image_height INTEGER
);
CREATE INDEX figures_section ON figures(section_id);
-- section_id ('SR15:7:41') makes both "7:41" and "SR15:7:41" phrase hits.
CREATE VIRTUAL TABLE chunks_fts USING fts5(
  text, section_id, section_title,
  tokenize = '{FTS_TOKENIZER}'
);
CREATE VIRTUAL TABLE figures_fts USING fts5(
  label, caption, section_title,
  tokenize = '{FTS_TOKENIZER}'
);
-- Reserved for Issue #5/#9 (EmbeddingGemma 2). Empty in this version.
-- embedding: little-endian float32[dim], L2-normalised.
CREATE TABLE chunk_vectors (
  chunk_seq INTEGER PRIMARY KEY REFERENCES chunks(seq),
  model     TEXT NOT NULL,
  dim       INTEGER NOT NULL,
  embedding BLOB NOT NULL
);
CREATE TABLE figure_vectors (
  figure_id TEXT PRIMARY KEY REFERENCES figures(id),
  model     TEXT NOT NULL,
  dim       INTEGER NOT NULL,
  embedding BLOB NOT NULL
);
"""


def write_package(db_path: Path, manifest: dict, editions: list[dict], sources: list[dict],
                  sections: list[dict], chunks: list[dict], figures: list[dict]) -> None:
    if db_path.exists():
        db_path.unlink()
    con = sqlite3.connect(db_path)
    try:
        con.execute("PRAGMA foreign_keys = ON")
        con.execute("PRAGMA page_size = 4096")
        con.executescript(DDL)
        con.executemany(
            "INSERT INTO manifest(key, value) VALUES (?, ?)",
            [(k, json.dumps(v, ensure_ascii=False)) for k, v in manifest.items()])
        _insert(con, "editions", editions)
        _insert(con, "sources", sources)
        # Parents come before children in document order.
        _insert(con, "sections", sections)
        _insert(con, "chunks", chunks)
        _insert(con, "figures", figures)
        titles = {s["id"]: s["title"] for s in sections}
        con.executemany(
            "INSERT INTO chunks_fts(rowid, text, section_id, section_title) VALUES (?,?,?,?)",
            [(c["seq"], c["text"], c["section_id"], titles[c["section_id"]]) for c in chunks])
        con.executemany(
            "INSERT INTO figures_fts(rowid, label, caption, section_title) "
            "SELECT rowid, label, caption, ? FROM figures WHERE id = ?",
            [(titles[f["section_id"]], f["id"]) for f in figures])
        con.execute("INSERT INTO chunks_fts(chunks_fts) VALUES ('optimize')")
        con.execute("INSERT INTO figures_fts(figures_fts) VALUES ('optimize')")
        problems = con.execute("PRAGMA foreign_key_check").fetchall()
        if problems:
            raise ValueError(f"foreign key violations: {problems[:5]}")
        con.commit()
        con.execute("VACUUM")
    finally:
        con.close()


def _insert(con: sqlite3.Connection, table: str, rows: list[dict]) -> None:
    if not rows:
        return
    cols = list(rows[0].keys())
    con.executemany(
        f"INSERT INTO {table}({', '.join(cols)}) VALUES ({', '.join('?' * len(cols))})",
        [tuple(r[c] for c in cols) for r in rows])
