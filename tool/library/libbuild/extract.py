"""PDF text extraction and generic text cleanup.

Everything here is source-agnostic. What differs between sources (page range,
margins that hold running headers and footers, extra lines to drop) comes from
the source's `extract` block in sources.json.
"""

from __future__ import annotations

import ctypes
import re
import unicodedata
from dataclasses import dataclass
from pathlib import Path

import pypdfium2 as pdfium
import pypdfium2.raw as pdfium_c

# Marker for a line-end hyphen that PDFium reports (FPDFText_IsHyphen). It is
# resolved by `resolve_hyphens` and never reaches the package.
HYPHEN_MARK = "￾"

# Glyphs from the Adobe "Symbol" font come out of PDFium in the private-use
# area as U+F000 + <Symbol code>. Map the ones that carry meaning; drop the
# pieces used to draw large brackets and braces in formulas.
_SYMBOL = {
    0x28: "(", 0x29: ")", 0x2B: "+", 0x2D: "−", 0x3D: "=",
    0x44: "Δ", 0x46: "Φ", 0x47: "Γ", 0x4C: "Λ",
    0x50: "Π", 0x51: "Θ", 0x53: "Σ", 0x57: "Ω",
    0x59: "Ψ",
    0x61: "α", 0x62: "β", 0x63: "χ", 0x64: "δ",
    0x65: "ε", 0x66: "φ", 0x67: "γ", 0x68: "η",
    0x69: "ι", 0x6A: "ϕ", 0x6B: "κ", 0x6C: "λ",
    0x6D: "μ", 0x6E: "ν", 0x70: "π", 0x71: "θ",
    0x72: "ρ", 0x73: "σ", 0x74: "τ", 0x75: "υ",
    0x77: "ω", 0x78: "ξ", 0x79: "ψ", 0x7A: "ζ",
    0xA2: "′", 0xA3: "≤", 0xA5: "∞", 0xAE: "→",
    0xB0: "°", 0xB1: "±", 0xB2: "″", 0xB3: "≥",
    0xB4: "×", 0xB7: "•", 0xB8: "÷", 0xB9: "≠",
    0xBB: "≈", 0xD6: "√", 0xD7: "⋅", 0xE5: "∑",
    0xF2: "∫",
}
_SYMBOL_DROP = set(range(0xE6, 0xF0)) | set(range(0xF3, 0xFF))
SYMBOL_TABLE = {0xF000 + k: v for k, v in _SYMBOL.items()}
SYMBOL_TABLE.update({0xF000 + k: None for k in _SYMBOL_DROP})
# Any other glyph left in U+F000-U+F0FF (Symbol/Wingdings private-use codes,
# e.g. the Wingdings checkbox U+F06F in SK 16) is not readable text: drop it.
SYMBOL_TABLE.update({cp: None for cp in range(0xF000, 0xF100) if cp not in SYMBOL_TABLE})

# Words that follow a "suspended" compound hyphen in Swedish
# ("gas- och dimfilter", "lek- och motionsrum").
_SUSPENDED_NEXT = {"och", "eller", "samt", "respektive", "resp", "till", "som"}
_WORD = re.compile(r"[^\W\d_]+", re.UNICODE)


@dataclass(frozen=True)
class Line:
    page: int  # 1-based PDF page number
    text: str


def resolve_hyphens(text: str) -> str:
    """Resolve PDFium line-end hyphen markers.

    - "gas<H>och"   -> "gas- och"    (suspended compound before och/eller/...)
    - "SS<H>ISO"    -> "SS-ISO"      (hyphen after a capital or a digit, or
                                      before a capital or a digit, is real)
    - "befolk<H>ningen" -> "befolkningen" (ordinary hyphenation)
    """
    out: list[str] = []
    i = 0
    while True:
        j = text.find(HYPHEN_MARK, i)
        if j < 0:
            out.append(text[i:])
            break
        out.append(text[i:j])
        before = text[j - 1] if j > 0 else ""
        rest = text[j + 1:]
        # PDFium sometimes keeps a line break after the marker.
        stripped = rest.lstrip("\r\n")
        skipped = len(rest) - len(stripped)
        m = _WORD.match(stripped)
        nxt = m.group(0) if m else ""
        after = stripped[:1]
        if nxt.lower() in _SUSPENDED_NEXT and nxt.islower():
            out.append("- ")
        elif before.isupper() or before.isdigit() or after.isupper() or after.isdigit():
            out.append("-")
        elif not after or not after.isalpha():
            out.append("-")
        i = j + 1 + skipped
    return "".join(out)


def clean_text(text: str) -> str:
    text = resolve_hyphens(text)
    text = text.translate(SYMBOL_TABLE)
    text = unicodedata.normalize("NFC", text)
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = text.replace(" ", " ").replace("﻿", "")
    lines = []
    for raw in text.split("\n"):
        line = re.sub(r"[ \t]{2,}", " ", raw).strip()
        if line:
            lines.append(line)
    return "\n".join(lines)


def _page_text(page: pdfium.PdfPage, margins: dict) -> str:
    """Text of one page in PDFium reading order, without the margin areas.

    Characters are read one by one so that the line-end hyphen flag survives
    (get_text_bounded drops it).
    """
    width, height = page.get_size()
    x0 = margins.get("left", 0)
    x1 = width - margins.get("right", 0)
    y0 = margins.get("bottom", 0)
    y1 = height - margins.get("top", 0)
    tp = page.get_textpage()
    raw = tp.raw
    n = pdfium_c.FPDFText_CountChars(raw)
    l, r, b, t = (ctypes.c_double() for _ in range(4))
    units: list[str] = []
    for i in range(n):
        code = pdfium_c.FPDFText_GetUnicode(raw, i)
        if pdfium_c.FPDFText_IsGenerated(raw, i) == 1:
            # Generated spaces and line breaks have no reliable box.
            units.append(chr(code))
            continue
        ok = pdfium_c.FPDFText_GetCharBox(raw, i, l, r, b, t)
        if ok:
            cx = (l.value + r.value) / 2
            cy = (b.value + t.value) / 2
            if not (x0 <= cx <= x1 and y0 <= cy <= y1):
                continue
        if pdfium_c.FPDFText_IsHyphen(raw, i) == 1:
            units.append(HYPHEN_MARK)
            continue
        units.append(chr(code))
    joined = "".join(units)
    # Re-pair UTF-16 surrogates (characters outside the BMP).
    return joined.encode("utf-16-le", "surrogatepass").decode("utf-16-le", "replace")


def extract_lines(pdf_path: Path, cfg: dict) -> tuple[list[Line], dict[int, tuple[float, float]]]:
    """Return the cleaned lines of the configured page range, and page sizes.

    cfg keys (all optional):
      pages:        [first, last], 1-based and inclusive. Default: all pages.
      margins_pt:   {top, bottom, left, right} in PDF points; text whose
                    centre lies in a margin is dropped (running headers,
                    footers, page numbers).
      skip_pages:   PDF pages inside the range to leave out (contents pages,
                    blank pages).
      drop_lines:   regexes; a cleaned line that fully matches one is dropped.
    """
    doc = pdfium.PdfDocument(str(pdf_path))
    try:
        first, last = cfg.get("pages", [1, len(doc)])
        margins = cfg.get("margins_pt", {})
        drops = [re.compile(p) for p in cfg.get("drop_lines", [])]
        skip = set(cfg.get("skip_pages", []))
        lines: list[Line] = []
        sizes: dict[int, tuple[float, float]] = {}
        for pno in range(first, last + 1):
            if pno in skip:
                continue
            page = doc[pno - 1]
            sizes[pno] = page.get_size()
            for text in clean_text(_page_text(page, margins)).split("\n"):
                if text and not any(d.fullmatch(text) for d in drops):
                    lines.append(Line(pno, text))
        return lines, sizes
    finally:
        doc.close()


def page_count(pdf_path: Path) -> int:
    doc = pdfium.PdfDocument(str(pdf_path))
    try:
        return len(doc)
    finally:
        doc.close()
