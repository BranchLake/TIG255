"""Fallback parser: one section per PDF page.

Needs no knowledge of the document, so any PDF (for example a manufacturer
manual) can be added before anyone has written a heading list for it.
Section keys are "s<page>" (PDF page, 1-based), titles "Sida <label>".

Config: {"module": "pages"}
"""

from __future__ import annotations

from ..model import ParseContext, RawSection


def parse(ctx: ParseContext) -> list[RawSection]:
    sections: list[RawSection] = []
    seen: set[int] = set()
    for i, line in enumerate(ctx.lines):
        if line.page in seen:
            continue
        seen.add(line.page)
        label = ctx.page_label(line.page) or str(line.page)
        sections.append(RawSection(key=f"s{line.page}", number=None, title=f"Sida {label}",
                                   level=1, parent_key=None, heading_line=i, body_start=i))
    return sections
