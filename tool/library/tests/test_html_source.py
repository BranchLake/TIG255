"""The HTML source (MCF "Utrustning för skyddsrum") and the HTML parser."""

import json
import sqlite3

from conftest import PACKAGE_DIR
from libbuild.html_source import main_content, parse_html, slugify

CFG = {"start_marker": 'id="MainContent"', "end_marker": "Dela sidan med andra",
       "intro_key": "intro", "intro_title": "Intro"}

PAGE = """<html><nav>Meny</nav><h1 id="MainContent">Rubrik</h1>
<p>Inledning &amp; mer&nbsp;text</p><script>var x = 1;</script>
<ul class="accordion"><li><a href="#" class="accordion-title">Fr&#229;nluftskanal</a>
<div><p>Kanal.</p><p><img src="/a/b.jpg" alt="En kanal"/></p>
<h2>Fast luftsluss</h2><p>Text A</p><h3>Under</h3><p>Text B</p></div></li></ul>
<div><h2>Dela sidan med andra</h2></div><footer>Sidfot</footer></html>"""


def test_slugify_folds_swedish_letters():
    assert slugify("Övertrycksventil (Typ 1)") == "overtrycksventil-typ-1"


def test_parse_sections_text_and_images():
    secs = parse_html(PAGE, CFG)
    assert [(s.key, s.level) for s in secs] == [
        ("intro", 1), ("franluftskanal", 1), ("fast-luftsluss", 2), ("under", 3)]
    assert secs[0].lines == ["Inledning & mer text"]
    assert secs[1].lines == ["Kanal."]
    assert secs[1].images == [("/a/b.jpg", "En kanal")]
    assert secs[3].parent.key == "fast-luftsluss"
    text = " ".join(" ".join(s.lines) for s in secs)
    for absent in ("Meny", "Sidfot", "Dela sidan", "var x"):
        assert absent not in text


def test_main_content_stops_before_share_block():
    assert "Dela sidan" not in main_content(PAGE, CFG["start_marker"], CFG["end_marker"])


def test_mcfu_sections_in_package(db):
    ids = {r[0] for r in db.execute("SELECT id FROM sections WHERE source_id = 'MCFU'")}
    assert len(ids) == 40
    for key in ("fast-luftsluss", "gas-och-dimfilter", "automatisk-overtrycksventil",
                "skyddsrumsdorr-typ-3-sr-byggda-1992-och-framat", "utrustning-for-skyddsrum"):
        assert f"MCFU:{key}" in ids, key
    row = db.execute("SELECT parent_id, level FROM sections WHERE id = 'MCFU:gas-och-dimfilter'"
                     ).fetchone()
    assert tuple(row) == ("MCFU:skyddsfilter", 2)


def test_mcfu_footer_and_nav_absent(db):
    text = " ".join(r[0] for r in db.execute(
        "SELECT text FROM chunks WHERE section_id LIKE 'MCFU:%'"))
    assert "Dela sidan" not in text and "Senast granskad" not in text


def test_mcfu_figures(db):
    rows = db.execute("SELECT * FROM figures WHERE source_id = 'MCFU'").fetchall()
    assert len(rows) == 88
    assert all(r["image_path"] and r["page"] == 0 for r in rows)
    assert all((PACKAGE_DIR / r["image_path"]).is_file() for r in rows)
    assert any(r["caption"] == "Fånganordning för lampa" for r in rows)


def test_mcfu_source_row_is_web_without_pdf(db):
    r = db.execute("SELECT * FROM sources WHERE id = 'MCFU'").fetchone()
    assert r["kind"] == "web" and r["asset_path"] is None
    assert r["publisher"] == "Myndigheten för civilt försvar (MCF)"
    assert r["url"].startswith("https://www.mcf.se/")
