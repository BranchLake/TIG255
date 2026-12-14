"""Unit tests for the source-agnostic helpers (no package needed)."""

import sqlite3

from libbuild.chunking import MAX, chunk_lines
from libbuild.extract import HYPHEN_MARK as H
from libbuild.extract import Line, clean_text, resolve_hyphens
from libbuild.package import FTS_TOKENIZER


def test_hyphenation_is_joined():
    assert resolve_hyphens(f"befolk{H}ningen") == "befolkningen"


def test_suspended_compound_keeps_hyphen_and_space():
    assert resolve_hyphens(f"gas{H}och dimfilter") == "gas- och dimfilter"
    assert resolve_hyphens(f"toalett{H}och vattenkärl") == "toalett- och vattenkärl"


def test_hyphen_next_to_capital_or_digit_is_kept():
    assert resolve_hyphens(f"SS{H}ISO 11600") == "SS-ISO 11600"
    assert resolve_hyphens(f"FAG{H}filter") == "FAG-filter"


def test_symbol_font_and_swedish_letters():
    assert clean_text("högst 29C, 250 mm, åäö ÅÄÖ") == "högst 29°C, φ250 mm, åäö ÅÄÖ"


def _fts():
    con = sqlite3.connect(":memory:")
    con.execute(f"CREATE VIRTUAL TABLE t USING fts5(x, tokenize = '{FTS_TOKENIZER}')")
    con.executemany("INSERT INTO t(rowid, x) VALUES (?, ?)", [
        (1, "Utförande enligt 7:41"),
        (2, "se 7:4 och tabell 7:41a"),
        (3, "Kärlen får inte vara av trä"),
        (4, "far och mor"),
    ])
    return con


def _match(con, q):
    return sorted(r[0] for r in con.execute("SELECT rowid FROM t WHERE t MATCH ?", (q,)))


def test_tokenizer_matches_section_numbers_exactly():
    con = _fts()
    # "7:41" is indexed as the adjacent tokens 7, 41: the phrase finds 7:41
    # but neither 7:4 nor the table number 7:41a.
    assert _match(con, '"7:41"') == [1]
    assert _match(con, '"7:4"') == [2]
    assert _match(con, '"7:41a"') == [2]


def test_tokenizer_keeps_swedish_letters_distinct():
    con = _fts()
    assert _match(con, "får") == [3]
    assert _match(con, "far") == [4]


def test_chunks_are_verbatim_runs_of_lines():
    lines = [Line(1 + i // 30, f"Rad {i} med lite text. " * 3) for i in range(100)]
    chunks = chunk_lines(lines)
    assert "\n".join(c.text for c in chunks) == "\n".join(x.text for x in lines)
    assert all(len(c.text) <= MAX + 200 for c in chunks)
    assert chunks[0].page_start == 1 and chunks[-1].page_end == 4
