"""Section parsers. Each module has `parse(ctx: ParseContext) -> list[RawSection]`.

A source picks its parser with `"parser": {"module": "<name>", ...}` in
sources.json. To support a new document layout, add a module here and
register it below; the core pipeline does not change.
"""

from . import headings, numbered, pages

PARSERS = {
    "numbered": numbered.parse,
    "headings": headings.parse,
    "pages": pages.parse,
}
