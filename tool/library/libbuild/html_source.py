"""HTML (saved web page) sources.

The page is untrusted input: it is parsed with the stdlib `html.parser`
(never executed) and only text and image URLs are taken from it.

Config (`html` block of a source in sources.json):

  start_marker:  the page's main content begins at this text (the h1)
  end_marker:    the main content ends before the element that holds this
                 text (the page's "Senast granskad" line and the share block
                 "Dela sidan med andra"); a string or a list, the first found wins
  base_url:      absolute URL that relative <img src> are resolved against
  intro_key:     id key and
  intro_title:   title of the section holding the intro text before the
                 first accordion item
  max_images:    sanity limit

Sections: the intro, one level-1 section per accordion title, and one
section per h2 (level 2) / h3 (level 3) inside it. Ids are slugs of the
titles (ASCII, with the Swedish letters folded), e.g. `MCFU:fast-luftsluss`.
Sections have no pages: every page column is 0 (= "no page") and the app
shows the section title instead of "s. N".
Images are downloaded once into the build cache (tool/library/.cache/html/),
re-encoded without metadata and linked to the section they appear in.
"""

from __future__ import annotations

import hashlib
import html
import io
import re
import shutil
import urllib.parse
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

from PIL import Image

from . import sources as srcmod
from .chunking import chunk_lines
from .extract import Line

BLOCK = {"p", "div", "ul", "ol", "li", "tr", "table", "h1", "h2", "h3", "h4", "h5", "h6",
         "br", "section", "blockquote"}
SKIP = {"script", "style", "noscript", "svg", "iframe", "form", "nav", "footer", "button"}
_SLUG_FOLD = str.maketrans({"å": "a", "ä": "a", "ö": "o", "é": "e", "ü": "u"})


def slugify(title: str) -> str:
    s = title.casefold().translate(_SLUG_FOLD)
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-") or "x"


class _Sec:
    def __init__(self, key, title, level, parent):
        self.key, self.title, self.level, self.parent = key, title, level, parent
        self.lines: list[str] = []
        self.images: list[tuple[str, str]] = []  # (src, alt)


class _Extractor(HTMLParser):
    def __init__(self, intro_key: str, intro_title: str):
        super().__init__(convert_charrefs=True)
        self.sections: list[_Sec] = []
        self._keys: set[str] = set()
        self._cur = self._new(intro_key, intro_title, 1, None)
        self._acc: _Sec | None = None
        self._h2: _Sec | None = None
        self._buf = ""
        self._skip = 0
        self._heading: tuple[str, str] | None = None  # (tag, text so far)
        self._acc_title = False
        self._acc_text = ""
        self._in_h1 = False
        self._cell = 0

    def _new(self, key, title, level, parent):
        base, n = key, 2
        while key in self._keys:
            key, n = f"{base}-{n}", n + 1
        self._keys.add(key)
        s = _Sec(key, title, level, parent)
        self.sections.append(s)
        return s

    def _flush(self):
        text = re.sub(r"\s+", " ", self._buf.replace("\xa0", " ")).strip()
        self._buf = ""
        if text and text != "-":
            self._cur.lines.append(text)

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in SKIP:
            self._skip += 1
            return
        if self._skip:
            return
        if tag == "h1":
            self._in_h1 = True
            return
        if tag == "a" and "accordion-title" in (a.get("class") or ""):
            self._flush()
            self._acc_title, self._acc_text = True, ""
            return
        if tag in ("h2", "h3"):
            self._flush()
            self._heading = (tag, "")
            return
        if tag == "img" and a.get("src"):
            self._flush()
            self._cur.images.append((a["src"], re.sub(r"\s+", " ", a.get("alt") or "").strip()))
            return
        if tag in ("td", "th"):
            self._cell += 1
            if self._buf.strip():
                self._buf += " | "
            return
        if self._cell and tag in ("p", "div", "br"):
            self._buf += " "  # keep a table row on one line
            return
        if tag == "li":
            self._flush()
            self._buf = "- "
        elif tag in BLOCK:
            self._flush()

    def handle_endtag(self, tag):
        if tag in SKIP:
            self._skip = max(0, self._skip - 1)
            return
        if self._skip:
            return
        if tag == "h1":
            self._in_h1 = False
        elif tag == "a" and self._acc_title:
            self._acc_title = False
            title = re.sub(r"\s+", " ", self._acc_text.replace("\xa0", " ")).strip()
            self._h2 = None
            self._acc = self._cur = self._new(slugify(title), title, 1, None)
        elif tag in ("h2", "h3") and self._heading:
            title = re.sub(r"\s+", " ", self._heading[1].replace("\xa0", " ")).strip()
            self._heading = None
            if tag == "h2":
                parent = self._acc
                sec = self._new(slugify(title), title, 2 if parent else 1, parent)
                self._h2 = sec
            else:
                parent = self._h2 or self._acc
                sec = self._new(slugify(title), title, (parent.level + 1) if parent else 1, parent)
            self._cur = sec
        elif tag in ("td", "th"):
            self._cell = max(0, self._cell - 1)
        elif self._cell and tag in ("p", "div"):
            pass
        elif tag in BLOCK:
            self._flush()

    def handle_data(self, data):
        if self._skip or self._in_h1:
            return
        if self._acc_title:
            self._acc_text += data
        elif self._heading:
            self._heading = (self._heading[0], self._heading[1] + data)
        else:
            self._buf += data

    def close(self):
        super().close()
        self._flush()


def main_content(raw: str, start_marker: str, end_marker: str | list[str]) -> str:
    """The main content: from the element holding `start_marker` to before the
    element holding the first found end marker."""
    i = raw.find(start_marker)
    ends = [raw.find(m, i + 1) for m in ([end_marker] if isinstance(end_marker, str)
                                         else end_marker)]
    ends = [e for e in ends if e >= 0]
    if i < 0 or not ends:
        raise ValueError("html source: start or end marker not found")
    # Back up to the start of the element holding the end marker.
    j = raw.rfind("<", i, min(ends))
    return raw[raw.rfind("<", 0, i):j]


def parse_html(raw: str, cfg: dict) -> list[_Sec]:
    body = main_content(raw, cfg["start_marker"], cfg["end_marker"])
    ex = _Extractor(cfg["intro_key"], cfg["intro_title"])
    ex.feed(body)
    ex.close()
    return ex.sections


def fetch_image(url: str, cache: Path, warn) -> bytes | None:
    name = hashlib.sha256(url.encode()).hexdigest()[:24] + Path(urllib.parse.urlparse(url).path).suffix
    p = cache / name
    if p.is_file():
        return p.read_bytes()
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme != "https":
        warn(f"skipping non-https image {url}")
        return None
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "library-build/1"})
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read(20_000_000)
    except Exception as e:  # network down, 404 ...
        warn(f"could not download {url}: {e}")
        return None
    cache.mkdir(parents=True, exist_ok=True)
    p.write_bytes(data)
    return data


def build_html_source(src: dict, path: Path, fig_dir: Path, ordinal_start: int,
                     seq_start: int, warnings: list[str]):
    cfg = src["html"]
    prefix = src.get("id_prefix", src["id"])
    raw = path.read_text(encoding="utf-8", errors="replace")
    secs = parse_html(raw, cfg)
    cache = srcmod.CACHE_DIR / "html"
    fig_dir.mkdir(parents=True, exist_ok=True)

    sections, chunks, figures = [], [], []
    seq, n_img = seq_start, 0
    used_names: set[str] = set()
    for i, s in enumerate(secs):
        sid = f"{prefix}:{s.key}"
        parent = f"{prefix}:{s.parent.key}" if s.parent else None
        lines = [Line(page=0, text=t) for t in s.lines]
        sections.append({
            "id": sid, "source_id": src["id"], "number": None, "title": s.title,
            "level": s.level, "parent_id": parent, "ordinal": ordinal_start + i,
            "page_start": 0, "page_end": 0, "page_label_start": None, "page_label_end": None,
            "text": "\n".join(s.lines)})
        for c in chunk_lines(lines):
            seq += 1
            chunks.append({"seq": seq, "id": f"{sid}#{c.ordinal}", "section_id": sid,
                           "ordinal": c.ordinal, "page_start": 0, "page_end": 0,
                           "page_label_start": None, "page_label_end": None, "text": c.text})
        for url, alt in s.images:
            full = urllib.parse.urljoin(cfg["base_url"], url)
            data = fetch_image(full, cache, warnings.append)
            if data is None:
                continue
            try:
                with Image.open(io.BytesIO(data)) as im:
                    im = im.convert("RGB")
                    w, h = im.size
                    if w * h < 10_000:  # icons
                        continue
                    n_img += 1
                    stem = slugify(Path(urllib.parse.urlparse(full).path).stem)
                    name, k = f"{prefix}-bild-{stem}", 2
                    while name in used_names:
                        name, k = f"{prefix}-bild-{stem}-{k}", k + 1
                    used_names.add(name)
                    # re-encoding drops EXIF/GPS and any other metadata
                    im.save(fig_dir / f"{name}.jpg", "JPEG", quality=85, optimize=True,
                            progressive=True)
            except Exception as e:
                warnings.append(f"{src['id']}: bad image {full}: {e}")
                continue
            figures.append({
                "id": f"{prefix}:{name[len(prefix) + 1:]}", "source_id": src["id"],
                "section_id": sid, "kind": "figure", "number": None,
                "label": f"Bild {n_img}", "caption": alt or None, "page": 0,
                "page_label": None, "image_path": f"figures/{name}.jpg",
                "image_width": w, "image_height": h,
                "source_url": full})
    for f in figures:
        f.pop("source_url")
    return sections, chunks, figures
