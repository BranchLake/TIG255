"""Tests against the built package in assets/library/."""

import json
import re

import pytest
from PIL import Image

from conftest import LIBRARY_DIR, PACKAGE_DIR, REPO_ROOT
from libbuild.sources import load_config, sha256_of


def section(db, sid):
    row = db.execute("SELECT * FROM sections WHERE id = ?", (sid,)).fetchone()
    assert row is not None, f"section {sid} missing"
    return row


# --- SR 15 (the edition) -------------------------------------------------

def test_sr15_7_41_grundutrustning(db):
    s = section(db, "SR15:7:41")
    assert s["title"] == "Grundutrustning"
    assert s["parent_id"] == "SR15:7:4"
    assert "toalettkärl" in s["text"]
    assert "Vattenkärl" in s["text"]
    assert "Tabell 7:41a. Grundutrustning" in s["text"]
    # Must stop before 7:42 Iordningställanderitning.
    assert "skala 1:50" not in s["text"]
    assert (s["page_start"], s["page_end"]) == (105, 107)


def test_sr15_2_36_ovrigt(db):
    s = section(db, "SR15:2:36")
    assert s["title"] == "Övrigt"
    assert "genomföringar för\nantenn- och telefonledningar" in s["text"]
    assert "inom två dygn" in s["text"]
    # 2:4 Komponenter starts right after.
    assert "certifierade av ett ackrediterat" not in s["text"]


def test_sr15_9_11_fredsanvandning(db):
    s = section(db, "SR15:9:11")
    assert s["title"] == "Fredsanvändning"
    assert "två dygn" in s["text"]
    assert "enligt 7:43" in s["text"]
    # 9:12 Ansvar för underhåll starts right after.
    assert "oberoende av typ och ålder" not in s["text"]


def test_section_text_has_no_running_headers(db):
    for (text,) in db.execute("SELECT text FROM sections WHERE source_id IN ('SR15','SK16')"):
        for line in text.split("\n"):
            assert not line.startswith("Kapitel ") or ":" not in line[:12], line
            assert line not in ("SR 15", "SK 16")


# --- SK 16 ---------------------------------------------------------------

def test_sk16_rule_table_maps_rule_sets_to_years(db):
    s = section(db, "SK16:1")
    assert s["title"] == "Inledning"
    for row in ("A6 1938-1940", "Nskr 1961-1974", "TB78 1978-1992", "SR 1992-"):
        assert row in s["text"]
    assert (s["page_start"], s["page_label_start"]) == (5, "3")


def test_sk16_checkpoint_group_is_a_section(db):
    s = section(db, "SK16:4:14:03")
    assert s["title"] == "Skyddsdörr"
    assert s["parent_id"] == "SK16:4:14"
    assert "03a" in s["text"]
    assert "Gastät dörr" not in s["text"].split("\n")[0]


# --- OKK -----------------------------------------------------------------

def test_okk_skyddsrum(db):
    s = section(db, "OKK:skyddsrum")
    assert s["title"] == "Skyddsrum"
    assert "orange fyrkant med blå triangel" in s["text"]
    assert "Psykologiskt försvar" not in s["text"]


# --- MCF0197 (basis for the step list) ------------------------------------

READYING = [
    "tomning", "fredsinredning", "in-och-utrymningsvagar", "skyddsrumsdorrar",
    "montera-utrustning", "elcentral", "vattenkarl", "golvbrunn", "toalettutrymmen",
    "ritning", "tathet", "avbrott", "tips",
]


def test_mcf0197_readying_section(db):
    s = section(db, "MCF0197:iordningstallande")
    assert s["title"] == "Skyddsrummet ska kunna ställas i ordning på 48 timmar"
    assert "Så här ställs skyddsrummet i ordning:" in s["text"]
    children = [r["id"] for r in db.execute(
        "SELECT id FROM sections WHERE parent_id = ? ORDER BY ordinal", (s["id"],))]
    assert children == [f"MCF0197:iordningstallande:{k}" for k in READYING]
    assert "Fyll upp vattenkärlen." in section(db, "MCF0197:iordningstallande:vattenkarl")["text"]
    golv = section(db, "MCF0197:iordningstallande:golvbrunn")["text"]
    assert golv == "• Stäng ventil i golvbrunn eller ventilgrop."
    assert section(db, "MCF0197:iordningstallande:tips")["page_start"] == 15


def test_mcf0197_each_readying_step_has_own_chunk(db):
    for k in READYING:
        n = db.execute("SELECT count(*) FROM chunks WHERE section_id = ?",
                       (f"MCF0197:iordningstallande:{k}",)).fetchone()[0]
        assert n == 1, k


# --- Search --------------------------------------------------------------

def test_fts_finds_section_number_7_41(db):
    rows = db.execute(
        "SELECT c.section_id FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
        "WHERE chunks_fts MATCH ? ORDER BY bm25(chunks_fts, 1.0, 10.0, 3.0) LIMIT 3",
        ('"7:41"',)).fetchall()
    assert rows and rows[0]["section_id"] == "SR15:7:41"


def _fts_sections(db, query):
    return [r[0] for r in db.execute(
        "SELECT c.section_id FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
        "WHERE chunks_fts MATCH ? ORDER BY bm25(chunks_fts, 1.0, 10.0, 3.0)", (query,))]


def test_fts_finds_full_section_id_phrase(db):
    hits = _fts_sections(db, '"SR15:7:41"')
    assert hits and set(hits) == {"SR15:7:41"}


def test_fts_tokenizer_stored_in_package(db):
    sql = db.execute("SELECT sql FROM sqlite_master WHERE name = 'chunks_fts'").fetchone()[0]
    assert "unicode61 remove_diacritics 0" in sql


@pytest.mark.parametrize("word", ["får", "far", "dörrar", "dorrar", "vattenkärl", "vattenkarl"])
def test_fts_does_not_fold_swedish_letters(db, word):
    # Every hit in the text column must contain exactly the typed word:
    # "far" must not find "får", "dorrar" must not find "dörrar". (The
    # section_id column holds ASCII slugs such as "...:vattenkarl", so it is
    # left out here.)
    rows = db.execute(
        "SELECT c.text FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
        "WHERE chunks_fts MATCH ?", (f"text : {word}",)).fetchall()
    rx = re.compile(rf"(?<!\w){word}(?!\w)", re.IGNORECASE)
    for (text,) in rows:
        assert rx.search(text), text[:80]
    if word in ("får", "dörrar", "vattenkärl"):
        assert rows, word
    if word in ("dorrar", "vattenkarl"):
        assert not rows, word


def test_fts_keeps_swedish_letters(db):
    rows = db.execute(
        "SELECT c.section_id FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
        "WHERE chunks_fts MATCH 'vattenkärlen'").fetchall()
    assert "MCF0197:iordningstallande:vattenkarl" in {r["section_id"] for r in rows}


# --- Integrity -----------------------------------------------------------

def test_foreign_keys(db):
    assert db.execute("PRAGMA foreign_key_check").fetchall() == []


def test_every_chunk_section_exists_and_text_is_verbatim(db):
    rows = db.execute("SELECT c.id, c.text, s.text AS stext FROM chunks c "
                      "LEFT JOIN sections s ON s.id = c.section_id").fetchall()
    assert rows
    for r in rows:
        assert r["stext"] is not None, r["id"]
        assert r["text"] in r["stext"], r["id"]


def test_every_figure_points_to_existing_section(db):
    rows = db.execute("SELECT f.id, s.id AS sid FROM figures f "
                      "LEFT JOIN sections s ON s.id = f.section_id").fetchall()
    assert len(rows) > 50
    assert all(r["sid"] is not None for r in rows), [r["id"] for r in rows if r["sid"] is None]


def test_figure_images_exist_without_metadata(db):
    rows = db.execute("SELECT id, image_path, image_width, image_height FROM figures "
                      "WHERE image_path IS NOT NULL").fetchall()
    assert len(rows) > 50
    for r in rows:
        path = PACKAGE_DIR / r["image_path"]
        assert path.is_file(), r["id"]
        with Image.open(path) as im:
            assert im.size == (r["image_width"], r["image_height"])
            assert not im.getexif()
    sign = db.execute("SELECT image_path FROM figures WHERE id = 'SR15:fig7:43a'").fetchone()
    assert sign and sign[0]


def test_pages_are_within_source(db):
    counts = dict(db.execute("SELECT id, page_count FROM sources").fetchall())
    for table, cols in (("sections", ("page_start", "page_end")),
                        ("chunks", ("page_start", "page_end")), ("figures", ("page",))):
        src = "source_id" if table != "chunks" else \
            "(SELECT source_id FROM sections WHERE sections.id = chunks.section_id)"
        for row in db.execute(f"SELECT {src}, {', '.join(cols)} FROM {table}"):
            for p in row[1:]:
                if row[0] == "MCFU":  # web source: no pages, every page column is 0
                    assert p == 0, (table, p)
                    continue
                assert 1 <= p <= counts[row[0]], (table, row[0], p)


# --- Manifest ------------------------------------------------------------

MANIFEST_KEYS = {"library_version", "schema_version", "build_date", "language", "editions",
                 "sources", "fts_tokenizer", "counts", "vectors"}


def test_manifest_complete_and_matches_json(db, manifest_json):
    table = {k: json.loads(v) for k, v in db.execute("SELECT key, value FROM manifest")}
    assert set(table) == MANIFEST_KEYS
    assert table == manifest_json
    assert table["library_version"].count(".") == 2
    assert table["language"] == "sv"
    (edition,) = table["editions"]
    assert edition["id"] == "SR15"
    assert edition["title"] == "Skyddsrum SR 15"
    assert edition["shelter_type"] == "Typ 3"
    assert edition["construction_year_from"] == 1992
    assert edition["construction_year_to"] is None
    assert [s["id"] for s in table["sources"]] == ["SR15", "SK16", "MCF0197", "OKK", "MCFU"]
    roles = {s["id"]: (s["role"], s["edition_id"]) for s in table["sources"]}
    assert roles["SR15"] == ("edition", "SR15")
    assert roles["SK16"] == ("supporting", None)
    for s in table["sources"]:
        for key in ("title", "publisher", "year", "sha256", "page_count"):
            assert s[key], (s["id"], key)
        assert (s["asset_path"] is None) == (s["kind"] == "web"), s["id"]
    counts = table["counts"]
    assert counts["sections"] == db.execute("SELECT count(*) FROM sections").fetchone()[0]
    assert counts["chunks"] == db.execute("SELECT count(*) FROM chunks").fetchone()[0]


def test_manifest_matches_sources_json(manifest_json):
    cfg = load_config(LIBRARY_DIR / "sources.json")
    assert manifest_json["library_version"] == cfg["library"]["version"]
    assert {s["id"]: s["sha256"] for s in manifest_json["sources"]} == \
        {s["id"]: s["sha256"] for s in cfg["sources"]}


@pytest.mark.parametrize("idx", range(5))
def test_manifest_asset_path_exists_with_sha256(manifest_json, idx):
    src = manifest_json["sources"][idx]
    if src["kind"] == "web":  # the .htm is not bundled; sources.json points at it
        cfg = load_config(LIBRARY_DIR / "sources.json")
        path = REPO_ROOT / next(c for c in cfg["sources"] if c["id"] == src["id"])["local_path"]
        assert sha256_of(path) == src["sha256"]
        return
    path = REPO_ROOT / src["asset_path"]
    assert path.is_file(), src["asset_path"]
    assert sha256_of(path) == src["sha256"]


def test_vector_tables_are_empty_placeholders(db):
    for table in ("chunk_vectors", "figure_vectors"):
        assert db.execute(f"SELECT count(*) FROM {table}").fetchone()[0] == 0
