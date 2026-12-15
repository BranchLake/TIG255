"""Split section text into passage-sized chunks for retrieval and citations.

Chunks never cross a section boundary. Line breaks are kept as extracted, so
a chunk is a verbatim run of the section's lines.
"""

from __future__ import annotations

from dataclasses import dataclass

from .extract import Line

TARGET = 900    # characters; aim for chunks about this size
MAX = 1500      # cut anywhere (at a line end) past this size
MIN_TAIL = 200  # a shorter last chunk is merged into the previous one

_BREAK_BEFORE = ("•", "●", "Tabell ", "Figur ")


@dataclass
class Chunk:
    ordinal: int
    page_start: int
    page_end: int
    text: str


def _good_break(prev: str, nxt: str) -> bool:
    if nxt.startswith(_BREAK_BEFORE):
        return True
    return prev.endswith((".", ":", "!", "?")) and (nxt[:1].isupper() or nxt[:1].isdigit())


def chunk_lines(lines: list[Line]) -> list[Chunk]:
    groups: list[list[Line]] = []
    cur: list[Line] = []
    size = 0
    for i, line in enumerate(lines):
        cur.append(line)
        size += len(line.text) + 1
        nxt = lines[i + 1].text if i + 1 < len(lines) else None
        if nxt is None:
            break
        if size >= MAX or (size >= TARGET and _good_break(line.text, nxt)):
            groups.append(cur)
            cur, size = [], 0
    if cur:
        tail = sum(len(x.text) + 1 for x in cur)
        if groups and tail < MIN_TAIL:
            groups[-1].extend(cur)
        else:
            groups.append(cur)
    return [Chunk(ordinal=n + 1, page_start=g[0].page, page_end=g[-1].page,
                  text="\n".join(x.text for x in g)) for n, g in enumerate(groups)]
