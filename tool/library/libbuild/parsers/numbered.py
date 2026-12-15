"""Parser for documents with numbered sections and a table of contents.

Used for MCF/MSB handbooks such as SR 15 ("7:41 Grundutrustning") and
SK 16 ("4:14 Kommentarer till checklista"). The table of contents is the
authority: each entry is looked up in the body, in order, near the page the
contents list gives. Body lines that merely start with a section number
(cross references, list items) can therefore not start a section.

Config (`parser` block in sources.json):

  module:        "numbered"
  toc:           extract config for the contents pages, e.g.
                 {"pages": [2, 5], "margins_pt": {"top": 60, "bottom": 65}}
  toc_patterns:  list of {pattern, heading?, title?}. `pattern` is a regex
                 with the named groups `number`, `title` and `page`.
                 `heading` is how the heading looks in the body and `title`
                 is the stored title; both are format strings over
                 {number} and {title}. Defaults: "{number} {title}" and
                 "{title}".
  toc_page_offset: PDF page = contents page + offset (default 0).
  levels:        "digits" (SR style: 7 > 7:4 > 7:41, so 7:41 is a child of
                 7:4) or "colon" (SK style: 4 > 4:14 > 4:14:01).
  subsections:   optional list of {parent, pattern, number, sequential,
                 first}. Finds numbered sub-headings inside a parsed
                 section, e.g. the checkpoint groups "02. Luftsluss" in
                 SK 16 4:14. `pattern` has the groups `n` and `title`;
                 `number` formats the new number from {parent} and {n}.
                 With `sequential`, n must count up from `first` (as an
                 integer), which rejects numbered list items in the text.
"""

from __future__ import annotations

import re

from ..model import ParseContext, RawSection, find_heading, norm


def _toc_entries(ctx: ParseContext) -> list[dict]:
    cfg = ctx.cfg
    toc_lines = ctx.extract(cfg["toc"])
    patterns = []
    for p in cfg["toc_patterns"]:
        patterns.append((re.compile(p["pattern"]), p.get("heading", "{number} {title}"),
                         p.get("title", "{title}")))
    entries: list[dict] = []
    pending = ""
    for line in toc_lines:
        # A wrapped entry continues on the next line, so also try the
        # previous unmatched line joined with this one.
        texts = [line.text] + ([f"{pending} {line.text}"] if pending else [])
        for text, (rx, heading_fmt, title_fmt) in (
                (t, p) for t in texts for p in patterns):
            m = rx.match(text)
            if m:
                number = m.group("number")
                title = re.sub(r"\s+", " ", m.group("title")).strip()
                entries.append({
                    "number": number,
                    "title": title_fmt.format(number=number, title=title),
                    "heading": heading_fmt.format(number=number, title=title),
                    "page": int(m.group("page")) + cfg.get("toc_page_offset", 0),
                })
                pending = ""
                break
        else:
            pending = line.text
    return entries


def _level_and_parent(number: str, known: list[str], mode: str) -> tuple[int, str | None]:
    if ":" not in number:
        return 1, None
    if mode == "colon":
        parts = number.split(":")
        parent = ":".join(parts[:-1])
        return len(parts), parent if parent in known else None
    chapter, rest = number.split(":", 1)
    digits = re.match(r"\d*", rest).group(0)
    level = 1 + max(len(digits), 1)
    # Parent: the longest earlier number that is a proper prefix of the
    # digits ("7:4" for "7:41"; "9:3" for "9:31a", which sits next to
    # "9:31"), else the chapter.
    base = f"{chapter}:{digits}"
    parent = None
    for cand in known:
        if cand.startswith(chapter + ":") and base.startswith(cand) and cand != base:
            if parent is None or len(cand) > len(parent):
                parent = cand
    if parent is None and chapter in known:
        parent = chapter
    return level, parent


def parse(ctx: ParseContext) -> list[RawSection]:
    cfg = ctx.cfg
    lines = ctx.lines
    mode = cfg.get("levels", "digits")
    entries = _toc_entries(ctx)
    if not entries:
        raise ValueError(f"{ctx.source_id}: no table-of-contents entries found")
    sections: list[RawSection] = []
    known: list[str] = []
    cursor = 0
    for e in entries:
        pages = {e["page"], e["page"] + 1}
        hit = find_heading(lines, cursor, e["heading"], pages, max_lines=3, exact=True)
        if hit is None:
            # Contents and body titles can differ slightly; accept the number
            # plus the start of the title.
            hit = find_heading(lines, cursor, e["heading"], pages, max_lines=1,
                               min_prefix=len(norm(e["number"])) + 8)
        if hit is None:
            ctx.warn(f"heading for {e['number']} {e['title']!r} not found near page {e['page']}")
            continue
        idx, used = hit
        level, parent = _level_and_parent(e["number"], known, mode)
        sections.append(RawSection(key=e["number"], number=e["number"], title=e["title"],
                                   level=level, parent_key=parent, heading_line=idx,
                                   body_start=idx + used))
        known.append(e["number"])
        cursor = idx + used
    for sub in cfg.get("subsections", []):
        sections = _subsections(ctx, sections, sub)
    return sections


def _subsections(ctx: ParseContext, sections: list[RawSection], sub: dict) -> list[RawSection]:
    rx = re.compile(sub["pattern"])
    out: list[RawSection] = []
    for i, s in enumerate(sections):
        out.append(s)
        if s.key != sub["parent"]:
            continue
        end = sections[i + 1].heading_line if i + 1 < len(sections) else len(ctx.lines)
        expected = sub.get("first", 0)
        for j in range(s.body_start, end):
            m = rx.fullmatch(ctx.lines[j].text)
            if not m:
                continue
            n = m.group("n")
            if sub.get("sequential") and int(n) != expected:
                continue
            expected = int(n) + 1
            number = sub["number"].format(parent=s.key, n=n)
            out.append(RawSection(key=number, number=number,
                                  title=m.group("title").strip(), level=s.level + 1,
                                  parent_key=s.key, heading_line=j, body_start=j + 1))
    return out
