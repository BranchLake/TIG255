"""Data passed between the parsers and the core pipeline."""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field
from typing import Callable

from .extract import Line


@dataclass
class RawSection:
    """A section as found by a parser.

    `key` is the part of the id after "<prefix>:", e.g. "7:41" or
    "iordningstallande". `heading_line` is the index of the first line that
    belongs to the section (in `lines`); `body_start` is the first line of
    its text. The text runs until the next section's `heading_line`.
    """

    key: str
    number: str | None
    title: str
    level: int
    parent_key: str | None
    heading_line: int
    body_start: int


@dataclass
class ParseContext:
    source_id: str
    lines: list[Line]
    cfg: dict
    # Extract more lines from the same PDF with another `extract` config
    # (used for tables of contents outside the body page range).
    extract: Callable[[dict], list[Line]]
    warnings: list[str] = field(default_factory=list)
    # Printed page label for a PDF page (None when there is none).
    page_label: Callable[[int], str | None] = lambda page: str(page)

    def warn(self, msg: str) -> None:
        self.warnings.append(f"{self.source_id}: {msg}")


def norm(text: str) -> str:
    """Comparison form: NFC, case-folded, without whitespace and dot leaders."""
    text = unicodedata.normalize("NFC", text).casefold()
    return re.sub(r"[\s.…]+", "", text)


def find_heading(lines: list[Line], start: int, text: str, pages: set[int] | None,
                 max_lines: int = 3, min_prefix: int | None = None,
                 exact: bool = False) -> tuple[int, int] | None:
    """Find the first line index >= start where `text` begins.

    The heading may be wrapped over up to `max_lines` lines. Returns
    (line index, number of lines the heading occupies), or None. With
    `exact`, the lines must hold exactly `text` (a heading); otherwise they
    only have to start with it. With `min_prefix`, a line that starts with
    the first `min_prefix` comparison characters is accepted as a fallback.
    """
    target = norm(text)
    if not target:
        return None
    for i in range(start, len(lines)):
        if pages is not None and lines[i].page not in pages:
            if lines[i].page > max(pages):
                break
            continue
        acc = ""
        for k in range(max_lines):
            if i + k >= len(lines):
                break
            acc += norm(lines[i + k].text)
            if acc == target or (not exact and acc.startswith(target)):
                # The heading ends on this line if the line adds nothing past it.
                return i, k + 1
            if not target.startswith(acc):
                break
        if min_prefix is not None:
            first = norm(lines[i].text)
            if len(target) > min_prefix and first.startswith(target[:min_prefix]):
                return i, 1
    return None
