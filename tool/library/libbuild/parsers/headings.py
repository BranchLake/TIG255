"""Parser for documents without numbered sections (brochures, guidance).

Every section is listed in sources.json with a stable key, so ids do not
change when the extracted text changes slightly.

Config (`parser` block in sources.json):

  module:   "headings"
  sections: list, in document order, of
            {key, page, title?, starts_with?, parent?}
            - `title`: a heading line (possibly wrapped). The heading is not
              part of the section text.
            - `starts_with`: the section starts at the line that begins with
              this text, and that line stays in the section text. Use it for
              a bullet or paragraph that must be addressable on its own,
              e.g. one readying step. `title` is then the stored title
              (default: `starts_with` without a leading bullet).
            - `page`: PDF page (1-based) where the heading is; the next
              page is searched too.
            - `parent`: key of the parent section (default: none, level 1).
"""

from __future__ import annotations

from ..model import ParseContext, RawSection, find_heading

BULLETS = "•●▪–-"


def parse(ctx: ParseContext) -> list[RawSection]:
    lines = ctx.lines
    sections: list[RawSection] = []
    levels: dict[str, int] = {}
    cursor = 0
    for entry in ctx.cfg["sections"]:
        key = entry["key"]
        inline = "starts_with" in entry
        text = entry["starts_with"] if inline else entry["title"]
        pages = {entry["page"], entry["page"] + 1}
        hit = find_heading(lines, cursor, text, pages, max_lines=4, exact=not inline)
        if hit is None:
            raise ValueError(f"{ctx.source_id}: section {key!r} ({text!r}) not found "
                             f"on page {entry['page']}")
        idx, used = hit
        parent = entry.get("parent")
        if parent is not None and parent not in levels:
            raise ValueError(f"{ctx.source_id}: section {key!r} has unknown parent {parent!r}")
        level = levels[parent] + 1 if parent else 1
        levels[key] = level
        title = entry.get("title") or text.lstrip(BULLETS + " ")
        sections.append(RawSection(key=key, number=None, title=title, level=level,
                                   parent_key=parent, heading_line=idx,
                                   body_start=idx if inline else idx + used))
        cursor = idx + (1 if inline else used)
    return sections
