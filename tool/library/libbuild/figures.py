"""Figures and tables: caption detection and image rendering.

Config (`figures` block of a source in sources.json, all optional):

  captions: list of {kind, pattern, key, label, image}
      kind:    "figure" or "table"
      pattern: regex over a whole extracted line, with the group `number`
               and optionally `caption` (the caption text after the label).
      key:     id key, format string over {number}, e.g. "fig{number}".
      label:   the label as printed, e.g. "Figur {number}"; used to find the
               caption on the page.
      image:   where the graphic is relative to the caption: "above",
               "below", or null for no image (e.g. text tables).
  explicit: list of {key, page, caption, crop, bbox_pt?}
      For documents without numbered captions. `caption` must be text from
      that page (verbatim). `crop`: "images" (raster images on the page,
      the default), "graphics" (all non-text objects) or "page".
  overrides: {key: {gap_pt?, bbox_pt?}} for single figures whose crop the
      heuristics get wrong. `gap_pt` widens the grow distance; `bbox_pt`
      ([left, bottom, right, top] in PDF points) sets the crop outright.
      `bbox_pt` also works on explicit figures.
  stop_text: regexes; a text segment on the page that fully matches one
      ends a figure (e.g. the checklist row ids "03a" in SK 16).
  dpi: render resolution (default 110).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

import pypdfium2 as pdfium
import pypdfium2.raw as pdfium_c
from PIL import Image

from .extract import Line, _page_text, clean_text
from .model import norm

GAP_PT = 40.0  # graphics closer than this belong to the same figure
PAD_PT = 4.0
_HEADING = re.compile(r"^(?:\d+|[A-Z]):\d+[a-z]? [A-ZÅÄÖ]")


@dataclass
class Figure:
    key: str
    kind: str
    number: str | None
    label: str
    caption: str | None
    line: int | None  # index in the source's lines (None for explicit)
    page: int
    image: str | None  # "above" | "below" | "images" | "graphics" | "page" | None
    bbox_pt: tuple[float, float, float, float] | None = None
    gap_pt: float | None = None
    image_path: str | None = None
    width: int | None = None
    height: int | None = None


def find_figures(lines: list[Line], cfg: dict) -> list[Figure]:
    found: dict[str, Figure] = {}
    for spec in cfg.get("captions", []):
        rx = re.compile(spec["pattern"])
        for i, line in enumerate(lines):
            m = rx.fullmatch(line.text)
            if not m:
                continue
            number = m.group("number")
            caption = (m.groupdict().get("caption") or "").strip()
            # Wrapped captions (text-only fallback; `refine_captions` uses the
            # page layout when it can): up to three more lines that start
            # with a lower-case letter or a digit and are not a heading or
            # another caption.
            j = i + 1
            while caption and j < len(lines) and j <= i + 3 \
                    and lines[j].page == line.page \
                    and (lines[j].text[:1].islower() or lines[j].text[:1].isdigit()) \
                    and not _HEADING.match(lines[j].text) \
                    and not any(re.fullmatch(sp["pattern"], lines[j].text)
                                for sp in cfg.get("captions", [])):
                caption += " " + lines[j].text
                j += 1
            key = spec["key"].format(number=number)
            fig = Figure(key=key, kind=spec["kind"], number=number,
                         label=spec["label"].format(number=number),
                         caption=caption or None, line=i, page=line.page,
                         image=spec.get("image"))
            old = found.get(key)
            # The same label can appear twice (e.g. inside the drawing and
            # under it). Keep the one with the caption text.
            if old is None or len(fig.caption or "") > len(old.caption or ""):
                found[key] = fig
    for spec in cfg.get("explicit", []):
        found[spec["key"]] = Figure(key=spec["key"], kind=spec.get("kind", "figure"),
                                    number=None, label=spec.get("label", ""),
                                    caption=spec["caption"], line=None, page=spec["page"],
                                    image=spec.get("crop", "images"),
                                    bbox_pt=tuple(spec["bbox_pt"]) if spec.get("bbox_pt") else None)
    for key, ov in cfg.get("overrides", {}).items():
        if key not in found:
            raise ValueError(f"figure override for unknown figure {key!r}")
        if ov.get("bbox_pt"):
            found[key].bbox_pt = tuple(ov["bbox_pt"])
        if ov.get("gap_pt"):
            found[key].gap_pt = float(ov["gap_pt"])
    return sorted(found.values(), key=lambda f: (f.page, f.line if f.line is not None else -1))


def _caption_box(page: pdfium.PdfPage, fig: Figure) -> tuple[float, float, float, float] | None:
    """(left, bottom, right, top) of the caption label at the start of a line."""
    hit = _label_hit(page, fig)
    if hit is None:
        return None
    tp = page.get_textpage()
    idx, count = hit
    l, b, r, t = tp.get_charbox(idx)
    l2, b2, r2, t2 = tp.get_charbox(idx + count - 1)
    return (min(l, l2), min(b, b2), max(r, r2), max(t, t2))


def _label_hit(page: pdfium.PdfPage, fig: Figure) -> tuple[int, int] | None:
    """(char index, count) of the caption label at the start of a line."""
    tp = page.get_textpage()
    raw = tp.raw
    want = norm(fig.label + (" " + fig.caption if fig.caption else ""))[:40]
    searcher = tp.search(fig.label, match_case=True)
    best = None
    while True:
        hit = searcher.get_next()
        if hit is None:
            break
        idx, count = hit
        prev = pdfium_c.FPDFText_GetUnicode(raw, idx - 1) if idx > 0 else 10
        if chr(prev) not in "\r\n":
            continue
        score = 2 if norm(tp.get_text_range(idx, count + 60)).startswith(want) else 1
        if best is None or score > best[0]:
            best = (score, (idx, count))
    return best[1] if best else None


def caption_from_layout(page: pdfium.PdfPage, fig: Figure) -> str | None:
    """Read a caption with its wrapped lines from the page layout.

    Captions set with a hanging indent (label at the left, text in a column
    to its right) continue on rows whose text starts at the caption text's
    left edge, one line pitch down. Body text, table rows and the next
    heading start further left, which ends the caption. Returns None when
    the caption is not laid out that way.
    """
    hit = _label_hit(page, fig)
    if hit is None:
        return None
    tp = page.get_textpage()
    raw = tp.raw
    idx, count = hit
    _, lb, lr, lt = tp.get_charbox(idx + count - 1)
    n = pdfium_c.FPDFText_CountChars(raw)
    cap_x = None
    for i in range(idx + count, min(n, idx + count + 12)):
        ch = chr(pdfium_c.FPDFText_GetUnicode(raw, i))
        if ch in ".: \t\r\n" or pdfium_c.FPDFText_IsGenerated(raw, i) == 1:
            continue
        l, b, r, t = tp.get_charbox(i)
        if l > lr + 2:
            cap_x = l
        break
    if cap_x is None:
        return None
    rows = _text_rows(page)
    first = [r for r in rows if r[1] <= lt and r[3] >= lb and r[2] > cap_x]
    if not first:
        return None
    cur = max(first, key=lambda r: r[3])
    bottom = min(r[1] for r in first)
    for _ in range(6):
        nxt = [r for r in rows if cur[1] - 12 <= r[3] < cur[1] + 2 and r[1] < cur[1] - 4]
        if not nxt:
            break
        row = max(nxt, key=lambda r: r[3])
        if abs(row[0] - cap_x) > 3:
            break  # starts left of (or right of) the caption column: not a caption line
        bottom = row[1]
        cur = row
    width, height = page.get_size()
    text = _page_text(page, {"left": cap_x - 1.5, "right": 0,
                             "bottom": bottom - 0.5, "top": height - (lt + 3)})
    caption = " ".join(clean_text(text).split("\n")).strip()
    return caption or None


def refine_captions(pdf_path: Path, figures: list[Figure], warn) -> None:
    """Replace text-rule captions by layout-read ones where the layout allows."""
    doc = pdfium.PdfDocument(str(pdf_path))
    try:
        for f in figures:
            if f.line is None or not f.caption or not f.label:
                continue
            got = caption_from_layout(doc[f.page - 1], f)
            if got is None:
                continue
            # Sanity check: the layout caption starts like the text caption.
            if not norm(got).startswith(norm(f.caption)[:20]):
                warn(f"{f.key}: layout caption {got!r} disagrees with {f.caption!r}; kept the latter")
                continue
            f.caption = got
    finally:
        doc.close()


def _objects(page: pdfium.PdfPage, kinds: set[int]):
    for obj in page.get_objects(max_depth=1):
        if obj.type in kinds:
            yield obj.type, obj.get_bounds()


def _region(page: pdfium.PdfPage, fig: Figure, margins: dict,
            other_captions: list[tuple[float, float]],
            stop_text: list[re.Pattern] = ()) -> tuple[float, float, float, float] | None:
    width, height = page.get_size()
    x0, x1 = margins.get("left", 0), width - margins.get("right", 0)
    y0, y1 = margins.get("bottom", 0), height - margins.get("top", 0)
    if fig.bbox_pt:
        return fig.bbox_pt
    if fig.image in ("images", "graphics", "page"):
        if fig.image == "page":
            return (x0, y0, x1, y1)
        kinds = {pdfium_c.FPDF_PAGEOBJ_IMAGE} if fig.image == "images" else {
            pdfium_c.FPDF_PAGEOBJ_IMAGE, pdfium_c.FPDF_PAGEOBJ_PATH,
            pdfium_c.FPDF_PAGEOBJ_FORM, pdfium_c.FPDF_PAGEOBJ_SHADING}
        boxes = [b for _, b in _objects(page, kinds)
                 if (b[2] - b[0]) * (b[3] - b[1]) > 400 and b[1] < y1 and b[3] > y0]
        if not boxes:
            return (x0, y0, x1, y1)
        return (max(x0, min(b[0] for b in boxes)), max(y0, min(b[1] for b in boxes)),
                min(x1, max(b[2] for b in boxes)), min(y1, max(b[3] for b in boxes)))

    cap = _caption_box(page, fig)
    if cap is None:
        return None
    _, cb, _, ct = cap
    # The band between this caption and the next caption (or the margin).
    if fig.image == "above":
        lo, hi = ct, y1
        for b, t in other_captions:
            if b > ct + 1:
                hi = min(hi, b)
    else:
        lo, hi = y0, cb
        for b, t in other_captions:
            if t < cb - 1:
                lo = max(lo, t)
    kinds = {pdfium_c.FPDF_PAGEOBJ_IMAGE, pdfium_c.FPDF_PAGEOBJ_PATH,
             pdfium_c.FPDF_PAGEOBJ_FORM, pdfium_c.FPDF_PAGEOBJ_SHADING}
    cands = []
    for _, (l, b, r, t) in _objects(page, kinds):
        b, t = max(b, lo), min(t, hi)
        if t - b < 0.5 and (r - l) < 0.5:
            continue
        if t < b or r < x0 or l > x1:
            continue
        cands.append((max(l, x0), b, min(r, x1), t))
    if not cands:
        return None
    # Body text that spans most of the column ends the figure: clip the
    # band at the nearest such line beyond the caption.
    rows = _text_rows(page)
    wide = _stop_rows(page, rows, 0.42 * (x1 - x0), stop_text)
    if fig.image == "above":
        stops = [r for r in wide if r[1] > ct + 2]
        if stops:
            stop = min(stops, key=lambda r: r[1])
            # A paragraph's short last lines (same left edge, next line
            # down) belong to the text too, not to the figure.
            cut = stop[1]
            for r in sorted(rows, key=lambda r: -r[3]):
                if ct + 2 < r[1] and cut - 18 <= r[3] < cut and abs(r[0] - stop[0]) <= 2:
                    cut = r[1]
            hi = min(hi, cut)
    else:
        stops = [r[3] for r in wide if r[3] < cb - 2]
        if stops:
            lo = max(lo, max(stops))
    cands = [(l, max(b, lo), r, min(t, hi)) for l, b, r, t in cands if min(t, hi) > max(b, lo)]
    # Grow from the caption edge while the next graphic is close enough.
    chosen = []
    gap = fig.gap_pt or GAP_PT
    if fig.image == "above":
        bottom = top = ct
        for c in sorted(cands, key=lambda c: c[1]):
            if c[1] <= top + gap:
                chosen.append(c)
                top = max(top, c[3])
        top = min(top + PAD_PT, hi)
    else:
        bottom = top = cb
        for c in sorted(cands, key=lambda c: -c[3]):
            if c[3] >= bottom - gap:
                chosen.append(c)
                bottom = min(bottom, c[1])
        bottom = max(bottom - PAD_PT, lo)
    if not chosen or top - bottom < 10:
        return None
    left = min(c[0] for c in chosen)
    right = max(c[2] for c in chosen)
    return (max(x0, left - PAD_PT), bottom, min(x1, right + PAD_PT), top)


def _text_rows(page: pdfium.PdfPage) -> list[tuple[float, float, float, float, float]]:
    """Visual text rows (left, bottom, right, top, run): text segments merged
    when they overlap vertically by more than half the smaller height. `run`
    is the widest stretch of the row without a gap over 15 pt, so two labels
    on either side of a drawing do not count as one wide line."""
    tp = page.get_textpage()
    segs = sorted((tp.get_rect(i) for i in range(tp.count_rects())), key=lambda r: -r[3])
    rows: list[list] = []
    for seg in segs:
        l, b, r, t = seg
        for row in rows:
            overlap = min(t, row[3]) - max(b, row[1])
            if overlap > 0.5 * max(0.1, min(t - b, row[3] - row[1])):
                row[0], row[1] = min(row[0], l), min(row[1], b)
                row[2], row[3] = max(row[2], r), max(row[3], t)
                row[4].append(seg)
                break
        else:
            rows.append([l, b, r, t, [seg]])
    out = []
    for l, b, r, t, members in rows:
        run = best = 0.0
        start = end = None
        for sl, _, sr, _ in sorted(members):
            if end is None or sl - end > 15:
                start, end = sl, sr
            else:
                end = max(end, sr)
            run = end - start
            best = max(best, run)
        out.append((l, b, r, t, best))
    return out


def _stop_rows(page: pdfium.PdfPage, rows, min_width: float,
               stop_text: list[re.Pattern] = ()) -> list[tuple[float, float, float, float]]:
    """Rows at least `min_width` wide, plus text segments that fully match
    one of `stop_text`."""
    out = [r[:4] for r in rows if r[4] >= min_width]
    if stop_text:
        tp = page.get_textpage()
        for i in range(tp.count_rects()):
            l, b, r, t = tp.get_rect(i)
            if any(rx.fullmatch(tp.get_text_bounded(l, b, r, t).strip()) for rx in stop_text):
                out.append((l, b, r, t))
    return out


def _caption_extent(page: pdfium.PdfPage, fig: Figure) -> tuple[float, float] | None:
    """(bottom, top) of the whole caption, including wrapped lines."""
    box = _caption_box(page, fig)
    if box is None:
        return None
    bottom, top = box[1], box[3]
    if fig.caption and len(fig.caption) > 20:
        tp = page.get_textpage()
        hit = tp.search(fig.caption[-20:], match_case=True).get_next()
        if hit is not None:
            cb = tp.get_charbox(hit[0])
            if top - 60 < cb[1] < top:
                bottom = min(bottom, cb[1])
    return bottom, top


def render_figures(pdf_path: Path, figures: list[Figure], margins: dict, out_dir: Path,
                   prefix: str, dpi: int, warn, stop_text: list[str] = ()) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    stops = [re.compile(x) for x in stop_text]
    doc = pdfium.PdfDocument(str(pdf_path))
    try:
        by_page: dict[int, list[Figure]] = {}
        for f in figures:
            by_page.setdefault(f.page, []).append(f)
        for pno, figs in by_page.items():
            page = doc[pno - 1]
            width, height = page.get_size()
            caps = []
            for f in figs:
                if f.image in ("above", "below") or f.kind == "table":
                    ext = _caption_extent(page, f) if f.label else None
                    if ext:
                        caps.append(ext)
            for f in figs:
                if not f.image:
                    continue
                own = _caption_extent(page, f) if f.image in ("above", "below") else None
                others = [c for c in caps if own is None or c != own]
                region = _region(page, f, margins, others, stops)
                if region is None:
                    warn(f"{prefix}:{f.key}: no graphic found next to the caption on page {pno}")
                    continue
                l, b, r, t = region
                scale = dpi / 72
                bitmap = page.render(scale=scale, crop=(l, b, width - r, height - t))
                img = bitmap.to_pil()
                has_raster = any(True for _ in _objects_in(page, region,
                                                           {pdfium_c.FPDF_PAGEOBJ_IMAGE}))
                name = f"{prefix}-{f.key}".replace(":", "-")
                if has_raster:
                    path = out_dir / f"{name}.jpg"
                    img.convert("RGB").save(path, "JPEG", quality=78, optimize=True,
                                            progressive=True)
                else:
                    path = out_dir / f"{name}.png"
                    img.convert("RGB").quantize(colors=32).save(path, "PNG", optimize=True)
                f.image_path = path.name
                f.width, f.height = img.size
    finally:
        doc.close()


def _objects_in(page, region, kinds):
    l, b, r, t = region
    for _, (ol, ob, orr, ot) in _objects(page, kinds):
        w, h = orr - ol, ot - ob
        if w * h < 2000:
            continue  # logos and small marks
        if ol < r and orr > l and ob < t and ot > b:
            yield (ol, ob, orr, ot)


def strip_metadata_check(path: Path) -> bool:
    """True when the image file carries no EXIF/text metadata."""
    with Image.open(path) as im:
        return not im.info.get("exif") and not im.getexif()

