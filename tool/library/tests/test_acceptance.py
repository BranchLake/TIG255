"""Acceptance tests for Issue #2 (library package, build side).

These compare the built package in assets/library/ with the source PDFs
(read independently with pypdfium2's plain text API), and run the build
into temporary directories. They never write to assets/ or
officielladokument/.
"""

from __future__ import annotations

import ctypes
import difflib
import hashlib
import importlib.util
import json
import re
from functools import lru_cache
from pathlib import Path

import pypdfium2 as pdfium
import pypdfium2.raw as pdfium_c
import pytest
from PIL import Image

from conftest import LIBRARY_DIR, PACKAGE_DIR, REPO_ROOT

CONFIG = json.loads((LIBRARY_DIR / "sources.json").read_text(encoding="utf-8"))
SOURCES = {s["id"]: s for s in CONFIG["sources"]}
PDF_SOURCES = {k: v for k, v in SOURCES.items() if v.get("type", "pdf") == "pdf"}
WORD = re.compile(r"[0-9A-Za-zÅÄÖåäöÉéÜü]+")


# --- helpers ---------------------------------------------------------------

@lru_cache(maxsize=None)
def _doc(source_id: str) -> pdfium.PdfDocument:
    return pdfium.PdfDocument(str(REPO_ROOT / SOURCES[source_id]["local_path"]))


@lru_cache(maxsize=None)
def pdf_page(source_id: str, page: int) -> str:
    """Raw PDFium text of one page (1-based), soft-hyphen marker removed."""
    return _doc(source_id)[page - 1].get_textpage().get_text_range().replace("￾", "")


def words(text: str) -> list[str]:
    text = text.replace("￾", "").replace("­", "")
    return [w.lower() for w in WORD.findall(text)]


def norm(text: str) -> str:
    return " ".join(words(text))


def section(db, sid):
    row = db.execute("SELECT * FROM sections WHERE id = ?", (sid,)).fetchone()
    assert row is not None, f"section {sid} missing"
    return row


def _load_build():
    spec = importlib.util.spec_from_file_location("library_build", LIBRARY_DIR / "build.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _tree_digest(root: Path) -> dict[str, str]:
    return {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file()}


def _make_pdf(path: Path, pages: list[list[str]]) -> str:
    """Write a small PDF with a real text layer; return its sha256."""
    doc = pdfium.PdfDocument.new()
    for i, lines in enumerate(pages):
        page = pdfium_c.FPDFPage_New(doc.raw, i, 595, 842)
        y = 760
        for t in lines:
            obj = pdfium_c.FPDFPageObj_NewTextObj(doc.raw, b"Helvetica", ctypes.c_float(14))
            buf = (t + "\0").encode("utf-16-le")
            pdfium_c.FPDFText_SetText(
                obj, ctypes.cast(ctypes.c_char_p(buf), ctypes.POINTER(pdfium_c.FPDF_WCHAR)))
            pdfium_c.FPDFPageObj_Transform(obj, 1, 0, 0, 1, 72, y)
            pdfium_c.FPDFPage_InsertObject(page, obj)
            y -= 30
        pdfium_c.FPDFPage_GenerateContent(page)
        pdfium_c.FPDF_ClosePage(page)
    doc.save(str(path))
    doc.close()
    return hashlib.sha256(path.read_bytes()).hexdigest()


# --- 3. Verbatim text: whole-library word diff against the PDFs ------------

# Words that may be in the PDF but not in the section texts: running
# headers/footers ("Kapitel 7: Installationer", "SR 15 2022-02-04 95"),
# page numbers, and the headings themselves (stored as number + title).
HEADER_WORDS = {"kapitel", "sr", "sk", "bilaga", "skyddsrumskontroll"}


def _allowed_pdf_only(db, source_id: str) -> set[str]:
    allowed = set(HEADER_WORDS)
    for number, title in db.execute(
            "SELECT number, title FROM sections WHERE source_id = ?", (source_id,)):
        allowed.update(words(f"{number or ''} {title}"))
    return allowed


def _joinable(pdf_run: list[str], lib_run: list[str], allowed: set[str]) -> bool:
    """True if lib_run is pdf_run with only allowed words removed and words
    rejoined (hyphenation across a line or page break)."""
    target = "".join(lib_run)

    @lru_cache(maxsize=None)
    def ok(i: int, pos: int) -> bool:
        if i == len(pdf_run):
            return pos == len(target)
        w = pdf_run[i]
        if w in allowed or w.isdigit():
            if ok(i + 1, pos):
                return True
        return target.startswith(w, pos) and ok(i + 1, pos + len(w))

    return ok(0, 0)


@pytest.mark.parametrize("source_id", list(PDF_SOURCES))
def test_section_texts_are_verbatim_and_complete(db, source_id):
    """Every word of every page in the extract range is in the sections, in
    order, except running headers, page numbers and headings; and the
    sections hold no word that is not in the PDF."""
    src = SOURCES[source_id]
    first, last = src["extract"]["pages"]
    skip = set(src["extract"].get("skip_pages", []))
    pdf_words: list[str] = []
    pdf_pages: list[int] = []
    for p in range(first, last + 1):
        if p in skip:
            continue
        t = re.sub(r"(\w)-\s*\r?\n\s*(\w)", r"\1\2", pdf_page(source_id, p))
        w = words(t)
        pdf_words += w
        pdf_pages += [p] * len(w)
    lib_words: list[str] = []
    for (text,) in db.execute(
            "SELECT text FROM sections WHERE source_id = ? ORDER BY ordinal", (source_id,)):
        lib_words += words(text)

    allowed = _allowed_pdf_only(db, source_id)
    # Pages after the last section (SK 16 back cover with MSB's address) are
    # not part of any section.
    last_body_page = db.execute("SELECT max(page_end) FROM sections WHERE source_id = ?",
                                (source_id,)).fetchone()[0]
    problems = []
    sm = difflib.SequenceMatcher(None, pdf_words, lib_words, autojunk=False)
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            continue
        a, b = pdf_words[i1:i2], lib_words[j1:j2]
        if not b and all(w in allowed or w.isdigit() for w in a):
            continue  # header, page number or heading dropped from the text
        if b and _joinable(a, b, allowed):
            continue
        page = pdf_pages[min(i1, len(pdf_pages) - 1)]
        if not b and page > last_body_page:
            continue
        problems.append(f"p{page} {tag}: PDF {' '.join(a)[:80]!r} / LIB {' '.join(b)[:80]!r}")
    assert not problems, "\n".join(problems[:20])


# --- 3. Any section can be opened by id: boundaries and page ranges --------

# id -> (first words of the text, last words of the text, heading of the next
# section as printed in the PDF, or None)
SECTIONS = {
    "SR15:7:41": ("Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning",
                  "Infästning enligt avsnitt 6:26.", "7:42 Iordningställanderitning"),
    "SR15:2:36": ("I skyddsrummets stomme ska det finnas genomföringar för",
                  "för sitt ändamål inom två dygn.", "2:4 Komponenter"),
    "SR15:9:11": ("Enligt författningskraven i kapitel 2 får ett skyddsrum endast användas",
                  "får inte döljas av fredsinredningen.", "9:12 Ansvar för underhåll"),
    "SR15:7:43": ("Enligt författningskraven i kapitel 2 ska skyddsrummet förses med skyltar",
                  "Skyltarna ska vara monterade i fredstid.", "7:44 Förvaring av utrustning"),
    "SR15:6:32": ("Enligt författningskraven i kapitel 2 ska skyddsrummet klara att reducera",
                  "Skyddande konstruktion saknas 1,00", "6:4 Detaljutformning"),
    "SR15:A": ("Skyddsrum ska finnas inom s.k. skyddsrumstätorter.", "Örnsköldsvik Östersund",
               "Bilaga B"),
    "SK16:1": ("Skyddsrumskontroll SK 16 är en handbok för den som utför en",
               "Generellt undantag från krav på skyddsrumsbyggande.", "2 Skyddsrumsunderhåll"),
    "SK16:2:3": ("Beroende på när skyddsrummet tillkommit kan de tekniska kraven variera.",
                 "Iordningställanderitning X X", "2:4 Kontrollerbarhet"),
    "SK16:4:14:03": ("Figur 03.1a:", "monterbara skenor med skruvar.", "04. Gastät dörr"),
    "SK16:4:14:05": ("Figur 05.1:", "Beträffande antalet övertrycksventiler, se checkpunkt 5a.",
                     "06. Skyddslucka"),
    "SK16:4:14:13": ("Figur 13.1:", "Filter som är skadat ska utbytas mot nytt.",
                     "14. Tilluftskanal"),
    "MCF0197:iordningstallande": ("Som ägare till skyddsrum ansvarar du för att skyddsrummet kan",
                                  "Så här ställs skyddsrummet i ordning:",
                                  "• Töm skyddsrummet"),
    "MCF0197:iordningstallande:vattenkarl": ("• Fyll upp vattenkärlen.", "• Fyll upp vattenkärlen.",
                                             "• Stäng ventil i golvbrunn"),
    "MCF0197:iordningstallande:golvbrunn": ("• Stäng ventil i golvbrunn eller ventilgrop.",
                                            "• Stäng ventil i golvbrunn eller ventilgrop.",
                                            "• Montera upp toalettutrymmen"),
    "MCF0197:avveckling": ("Det finns ett stort antal skyddsrum i den befintliga bebyggelsen.",
                           "Skyddsrum får endast avvecklas om det finns särskilda skäl.", None),
    "OKK:skyddsrum": ("Du tillhör inget särskilt skyddsrum utan använder",
                      "nära din bostad, skola och ditt arbete.", "Psykologiskt försvar"),
    "OKK:telefonnummer": ("112 Akut nödsituation", "För barn och unga om kris och krig.", None),
}


@pytest.mark.parametrize("sid", list(SECTIONS))
def test_section_starts_and_stops_at_its_own_text(db, sid):
    start, end, next_heading = SECTIONS[sid]
    s = section(db, sid)
    text = norm(s["text"])
    assert text.startswith(norm(start)), s["text"][:120]
    assert text.endswith(norm(end)), s["text"][-120:]
    pages = "\n".join(pdf_page(s["source_id"], p) for p in range(s["page_start"], s["page_end"] + 2)
                      if p <= len(_doc(s["source_id"])))
    flat = norm(pages)
    assert norm(start) in norm(pdf_page(s["source_id"], s["page_start"])), "page_start wrong"
    assert norm(end) in norm(pdf_page(s["source_id"], s["page_end"])), "page_end wrong"
    if next_heading:
        # In the PDF, the next section's heading follows right after the end.
        after = flat.split(norm(end), 1)[1]
        after = re.sub(r"^(kapitel \d+ [a-zåäö ]+? )?(sr 15|sk 16)( \d+)+ ", "", after)
        assert after.lstrip().startswith(norm(next_heading)) or \
            norm(next_heading) in after[:200], after[:200]


def test_section_texts_keep_swedish_letters_and_have_no_page_furniture(db):
    for sid, text in db.execute("SELECT id, text FROM sections"):
        assert "￾" not in text and "�" not in text, sid
        assert not re.search(r"[-]", text), sid  # unmapped Symbol glyphs
        assert not re.search(r"å|ä|ö", text), sid  # decomposed åäö
        for line in text.split("\n"):
            assert not re.fullmatch(r"(SR 15|SK 16)?\s*\d{4}-\d{2}-\d{2}( \d+)?", line), (sid, line)
            assert not re.fullmatch(r"Kapitel \d+: .+", line), (sid, line)
    s = section(db, "SR15:A")["text"]
    for town in ("Alingsås", "Åkersberga", "Åmål", "Ängelholm", "Örebro", "Östersund"):
        assert town in s.split("\n")


_FURNITURE = re.compile(r"Kapitel \d+: .*|SR 15|SK 16|\d{4}-\d{2}-\d{2}( \d+)?|\d{1,2}"
                        r"|Bilaga [A-F]|SR 15 \d{4}-\d{2}-\d{2} \d+")


def _body(raw: str) -> str:
    """Page text without running header/footer lines and page numbers."""
    return "\n".join(l for l in raw.split("\r\n") if not _FURNITURE.fullmatch(l.strip()))


def test_every_nonempty_section_lies_on_its_pages(db):
    bad = []
    for sid, src, ps, pe, text in db.execute(
            "SELECT id, source_id, page_start, page_end, text FROM sections "
            "WHERE page_start > 0"):  # web sources have no pages
        w = words(text)
        if not w:
            continue
        span = norm("\n".join(_body(pdf_page(src, p)) for p in range(ps, pe + 1)))
        if " ".join(w[:5]) not in span or " ".join(w[-5:]) not in span:
            bad.append(sid)
    assert not bad, bad


# --- 4. MCF0197 readying steps pp. 14-15 ------------------------------------

def _pdf_bullets_p14() -> list[str]:
    raw = pdf_page("MCF0197", 14)
    body = raw.split("Så här ställs skyddsrummet i ordning:", 1)[1]
    return [norm("•" + b) for b in body.split("•")[1:]]


def test_mcf0197_every_bullet_is_one_section(db):
    bullets = _pdf_bullets_p14()
    assert len(bullets) == 9
    children = db.execute(
        "SELECT id, text FROM sections WHERE parent_id = 'MCF0197:iordningstallande' "
        "AND page_start = 14 ORDER BY ordinal").fetchall()
    assert [norm(t) for _, t in children] == bullets


def test_mcf0197_page15_paragraphs_are_sections(db):
    raw = pdf_page("MCF0197", 15)
    body = _body(raw.split("Skyddsrum kan endast avvecklas", 1)[0])
    on15 = db.execute(
        "SELECT text FROM sections WHERE parent_id = 'MCF0197:iordningstallande' "
        "AND page_start = 15 ORDER BY ordinal").fetchall()
    assert len(on15) == 4
    assert norm(" ".join(t for (t,) in on15)) == norm(body)


# --- 5. FTS5 ---------------------------------------------------------------

def _rank(db, match):
    seen = []
    for (sid,) in db.execute(
            "SELECT c.section_id FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
            "WHERE chunks_fts MATCH ? ORDER BY bm25(chunks_fts, 1.0, 10.0, 3.0)", (match,)):
        # The web page's section titles ("Skyltning", "Skyddsfilter") rank high on
        # purpose; these checks are about the PDF sources.
        if sid not in seen and not sid.startswith("MCFU:"):
            seen.append(sid)
    return seen


# (FTS expression as an app would build it from the user's words, expected
# section, must be within top n)
QUERIES = [
    ('"7:41"', "SR15:7:41", 1),
    ('"gastät" "dörr"', "SK16:4:14:04", 1),
    ('"övertrycksventil"', "SK16:4:14:05", 1),
    ('"golvbrunn"', "MCF0197:iordningstallande:golvbrunn", 1),
    ('"skyddsfilter"', "SK16:4:14:13", 1),
    ('"reservutgång"', "SK16:4:14:08", 1),
    ('"skyddsdörr"', "SK16:4:14:03", 1),
    ('"ventilationsaggregat"', "SK16:4:14:13", 1),
    ('"luftsluss"', "SK16:4:14:02", 1),
    ('"48" "timmar"', "MCF0197:iordningstallande", 1),
    ('"skyltning"', "MCF0197:skyltning", 1),
    ('"fredsanvändning"', "SR15:9:11", 1),
    ('"iordningställande" "två" "dygn"', "SR15:9:11", 3),
    ('"ansvar" "för" "underhåll"', "SR15:9:12", 3),
    ('"vattenkärl"', "SR15:7:41", 3),
    ('"vattenkärl"*', "MCF0197:iordningstallande:vattenkarl", 1),
    ('"toalett"*', "MCF0197:iordningstallande:toalettutrymmen", 3),
    ('"SK16:4:14:03"', "SK16:4:14:03", 1),
    ('"9:31a"', "SR15:9:31a", 1),
    ('Östersund', "SR15:A", 1),
]


@pytest.mark.parametrize("match,expected,top", QUERIES)
def test_fts_realistic_queries_rank_expected_section(db, match, expected, top):
    ranked = _rank(db, match)
    assert expected in ranked[:top], (match, ranked[:5])


def test_fts_far_does_not_match_far_with_ring(db):
    for (text,) in db.execute(
            "SELECT c.text FROM chunks_fts JOIN chunks c ON c.seq = chunks_fts.rowid "
            "WHERE chunks_fts MATCH 'text : får'"):
        assert re.search(r"(?<!\w)får(?!\w)", text, re.IGNORECASE)
    assert db.execute("SELECT count(*) FROM chunks_fts WHERE chunks_fts MATCH 'text : far'"
                      ).fetchone()[0] == 0


def test_figures_fts_finds_caption(db):
    rows = db.execute("SELECT f.id FROM figures_fts JOIN figures f ON f.rowid = figures_fts.rowid "
                      "WHERE figures_fts MATCH 'skyddsrumsskylt'").fetchall()
    assert "SR15:fig7:43a" in [r[0] for r in rows]


# --- 6. Figures -------------------------------------------------------------

def test_figure_page_lies_in_its_section(db):
    rows = db.execute("SELECT f.id, f.page, s.page_start, s.page_end FROM figures f "
                      "JOIN sections s ON s.id = f.section_id").fetchall()
    bad = [r[0] for r in rows if not (r[2] <= r[1] <= r[3])]
    assert not bad, bad


def test_figure_folder_matches_table_and_has_no_metadata(db):
    referenced = {r[0].split("/", 1)[1] for r in db.execute(
        "SELECT image_path FROM figures WHERE image_path IS NOT NULL")}
    on_disk = {p.name for p in (PACKAGE_DIR / "figures").iterdir()}
    assert referenced == on_disk
    for name in on_disk:
        data = (PACKAGE_DIR / "figures" / name).read_bytes()
        for marker in (b"Exif", b"GPS", b"eXIf", b"tEXt", b"iTXt", b"zTXt", b"XMP", b"<x:xmpmeta"):
            assert marker not in data, (name, marker)
        with Image.open(PACKAGE_DIR / "figures" / name) as im:
            assert not im.getexif()


def test_figure_labels_and_captions_are_on_their_page(db):
    for fid, src, label, cap, page in db.execute(
            "SELECT id, source_id, label, caption, page FROM figures WHERE page > 0"):
        raw = norm(pdf_page(src, page))
        if src in ("SR15", "SK16"):
            assert norm(label) in raw, fid
        if cap:
            assert norm(cap) in raw, fid


# Captions that wrap onto further lines in SR 15, with the full printed text.
FULL_CAPTIONS = {
    "SR15:fig5:22a": "Plan av skyddsrummet med en omkringliggande 5,0 m bred zon",
    "SR15:tab6:12a": "Vapenlast när avståndet från maximal zongräns enligt 5:22 till utsida "
                     "begränsande konstruktion är minst 5,0 m",
    "SR15:tab6:12b": "Vapenlast när avståndet från maximal zongräns enligt 5:22 till utsida "
                     "begränsande konstruktion understiger 5,0 m",
    "SR15:tab6:32b": "Koefficient kk för skyddande konstruktion med högst 5 % öppningar",
    "SR15:figD:1a": "Arkivbomben. Fiktiv cylindrisk bomb vars lasteffekt motsvarar en 250 kg "
                    "minbomb. Nosen och den bakre delen består av icke splittergivande massor, "
                    "varför dessa partier inte beaktas.",
    "SR15:fig7:11a": "Principiell utformning av ett ventilationssystem för skyddsrum",
    "SR15:fig6:42e": "Schematisk illustration av armeringsutformning vid skjuvarmering av "
                     "skyddsrummets begränsande stomme",
    "SR15:fig7:12c": "Utformning av uteluftskanalen då genomföringen är placerad under marken. "
                     "Mått i mm.",
}


@pytest.mark.parametrize("fid", list(FULL_CAPTIONS))
def test_wrapped_captions_are_complete(db, fid):
    cap = db.execute("SELECT caption FROM figures WHERE id = ?", (fid,)).fetchone()[0]
    assert cap == FULL_CAPTIONS[fid]


def test_key_figures_have_images(db):
    for fid in ("SR15:fig7:43a", "SK16:fig03.1a", "SK16:fig04.1a", "SK16:fig05.1",
                "SK16:fig05.2", "SK16:fig13.1", "SK16:fig13.2", "SK16:fig15.1",
                "MCF0197:bild-s8", "OKK:bild-s20"):
        path, w, h = db.execute("SELECT image_path, image_width, image_height FROM figures "
                                "WHERE id = ?", (fid,)).fetchone()
        assert path and w >= 150 and h >= 100, fid


# --- 7. SK 16 kap. 1 rule table (needed by Issue #10) ------------------------

RULE_ROW = re.compile(r"^(?P<rule>[A-Za-z]+\d*(?: \d)?) (?P<from>\d{4})-(?P<to>\d{4})?(?: |$)")


def test_sk16_rule_table_rows_are_parseable(db):
    text = section(db, "SK16:1")["text"]
    assert "Regelverk Giltighetstid Kommentar" in text
    rows = {m["rule"]: (int(m["from"]), int(m["to"]) if m["to"] else None)
            for m in map(RULE_ROW.match, text.split("\n")) if m}
    assert rows == {
        "A6": (1938, 1940), "S3": (1940, 1945), "S7": (1945, 1950),
        "Dispens 1": (1945, 1948), "Askr": (1950, 1961), "Dispens 2": (1955, 1961),
        "Dispens 3": (1957, 1976), "Nskr": (1961, 1974), "TB74": (1974, 1978),
        "TB78": (1978, 1992), "SR": (1992, None), "Dispens 4": (2003, None),
    }


def test_edition_year_range_agrees_with_rule_table(db):
    ed = db.execute("SELECT construction_year_from, construction_year_to FROM editions "
                    "WHERE id = 'SR15'").fetchone()
    assert tuple(ed) == (1992, None)


# --- 1. Manifest against the real files --------------------------------------

def test_manifest_sources_match_pdfs(manifest_json, db):
    for s in manifest_json["sources"]:
        if s["kind"] == "web":
            assert s["asset_path"] is None and s["page_count"] == 1
            continue
        assert s["page_count"] == len(_doc(s["id"])), s["id"]
        assert s["asset_path"] == SOURCES[s["id"]]["local_path"]
    assert manifest_json["schema_version"] == 1
    assert re.fullmatch(r"\d{4}-\d{2}-\d{2}", manifest_json["build_date"])
    assert manifest_json["vectors"]["status"] == "empty"
    assert manifest_json["counts"]["figures"] == db.execute(
        "SELECT count(*) FROM figures").fetchone()[0]
    assert manifest_json["counts"]["figure_images"] == db.execute(
        "SELECT count(*) FROM figures WHERE image_path IS NOT NULL").fetchone()[0]


# --- 2. Reproducible build and sha256 check (builds into tmp_path) ---------

def test_rebuild_is_byte_identical_to_committed_package(tmp_path):
    build = _load_build()
    manifest = json.loads((PACKAGE_DIR / "manifest.json").read_text(encoding="utf-8"))
    out = tmp_path / "out"
    assert build.main(["--build-date", manifest["build_date"], "--out", str(out)]) == 0
    assert _tree_digest(out) == _tree_digest(PACKAGE_DIR)


def test_build_fails_on_sha256_mismatch_and_writes_nothing(tmp_path):
    cfg = json.loads(json.dumps(CONFIG))
    cfg["sources"][0]["sha256"] = "0" * 64
    conf = tmp_path / "sources.json"
    conf.write_text(json.dumps(cfg, ensure_ascii=False), encoding="utf-8")
    out = tmp_path / "out"
    with pytest.raises(ValueError, match="sha256 mismatch"):
        _load_build().main(["--config", str(conf), "--out", str(out), "--build-date", "2026-12-14"])
    assert not out.exists()


def test_build_fails_on_tampered_source_file(tmp_path):
    pdf = tmp_path / "okk.pdf"
    pdf.write_bytes((REPO_ROOT / SOURCES["OKK"]["local_path"]).read_bytes() + b"x")
    cfg = {"library": CONFIG["library"], "editions": [],
           "sources": [{**SOURCES["OKK"], "local_path": str(pdf)}]}
    conf = tmp_path / "sources.json"
    conf.write_text(json.dumps(cfg, ensure_ascii=False), encoding="utf-8")
    with pytest.raises(ValueError, match="sha256 mismatch"):
        _load_build().main(["--config", str(conf), "--out", str(tmp_path / "out")])


# --- 8. Source-agnostic: a new source needs only a sources.json entry ------

def test_new_source_with_pages_parser_builds_without_code_changes(tmp_path):
    import sqlite3
    pdf = tmp_path / "manual.pdf"
    sha = _make_pdf(pdf, [["Testkälla sida ett", "Vattenkärl ska fyllas före drift."],
                          ["Sida två om gastät dörr", "Dörren får inte vara skadad."]])
    cfg = {"library": {"version": "2026.12.99"}, "editions": [],
           "sources": [{"id": "TEST", "title": "Testtillverkare – manual", "publisher": "Test AB",
                        "year": 2026, "edition": None, "local_path": str(pdf), "sha256": sha,
                        "parser": {"module": "pages"}}]}
    conf = tmp_path / "sources.json"
    conf.write_text(json.dumps(cfg, ensure_ascii=False), encoding="utf-8")
    out = tmp_path / "out"
    build = _load_build()
    assert build.main(["--config", str(conf), "--out", str(out), "--build-date", "2026-12-14"]) == 0
    con = sqlite3.connect(out / "library.sqlite")
    secs = con.execute("SELECT id, title, page_start, text FROM sections ORDER BY ordinal").fetchall()
    assert secs == [("TEST:s1", "Sida 1", 1, "Testkälla sida ett\nVattenkärl ska fyllas före drift."),
                    ("TEST:s2", "Sida 2", 2, "Sida två om gastät dörr\nDörren får inte vara skadad.")]
    hits = con.execute("SELECT c.section_id FROM chunks_fts JOIN chunks c "
                       "ON c.seq = chunks_fts.rowid WHERE chunks_fts MATCH 'gastät'").fetchall()
    assert hits == [("TEST:s2",)]
    man = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
    assert man["library_version"] == "2026.12.99"
    assert [s["id"] for s in man["sources"]] == ["TEST"]
    assert man["sources"][0]["role"] == "supporting" and man["sources"][0]["page_count"] == 2
    # Reproducible for this small build too.
    out2 = tmp_path / "out2"
    assert build.main(["--config", str(conf), "--out", str(out2), "--build-date", "2026-12-14"]) == 0
    assert _tree_digest(out) == _tree_digest(out2)


# --- 10. Licences -------------------------------------------------------------

def test_requirements_have_no_agpl_dependency():
    from importlib.metadata import distributions
    req = (LIBRARY_DIR / "requirements.txt").read_text(encoding="utf-8")
    assert "pymupdf" not in req.lower() and "fitz" not in req.lower()
    for d in distributions():
        lic = " ".join(filter(None, [d.metadata.get("License-Expression"),
                                     d.metadata.get("License"),
                                     *(d.metadata.get_all("Classifier") or [])]))
        assert "AGPL" not in lic and "Affero" not in lic, d.metadata["Name"]
