"""Loading sources.json, locating each source file and verifying its sha256."""

from __future__ import annotations

import hashlib
import json
import shutil
import urllib.request
from pathlib import Path

LIBRARY_DIR = Path(__file__).resolve().parent.parent  # tool/library
REPO_ROOT = LIBRARY_DIR.parent.parent
CACHE_DIR = LIBRARY_DIR / ".cache"

REQUIRED_SOURCE_KEYS = ("id", "title", "publisher", "year", "sha256")


def load_config(path: Path) -> dict:
    cfg = json.loads(path.read_text(encoding="utf-8"))
    ids = set()
    edition_ids = {e["id"] for e in cfg.get("editions", [])}
    for src in cfg["sources"]:
        missing = [k for k in REQUIRED_SOURCE_KEYS if k not in src]
        if missing:
            raise ValueError(f"source {src.get('id')!r} lacks {missing}")
        if src.get("type", "pdf") == "pdf" and "parser" not in src:
            raise ValueError(f"source {src['id']!r} lacks 'parser'")
        if src.get("type") == "html" and "html" not in src:
            raise ValueError(f"source {src['id']!r} lacks 'html'")
        if not (src.get("local_path") or src.get("url")):
            raise ValueError(f"source {src['id']!r} needs local_path or url")
        if src["id"] in ids:
            raise ValueError(f"duplicate source id {src['id']!r}")
        if src.get("edition") is not None and src["edition"] not in edition_ids:
            raise ValueError(f"source {src['id']!r} refers to unknown edition {src['edition']!r}")
        ids.add(src["id"])
    return cfg


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def locate(src: dict, source_dir: Path | None) -> Path:
    """Find the source PDF and verify it. Order:

    1. `local_path` (relative to the repo root, or absolute)
    2. `--source-dir/<file name>` given on the command line
    3. the download cache tool/library/.cache/<id>.pdf
    4. download `url` into the cache
    """
    candidates: list[Path] = []
    if src.get("local_path"):
        p = Path(src["local_path"])
        candidates.append(p if p.is_absolute() else REPO_ROOT / p)
    name = Path(src.get("local_path") or src.get("url", "")).name
    if source_dir and name:
        candidates.append(source_dir / name)
    cached = CACHE_DIR / f"{src['id']}.pdf"
    candidates.append(cached)
    for p in candidates:
        if p.is_file():
            _verify(p, src)
            return p
    if not src.get("url"):
        raise FileNotFoundError(f"source {src['id']!r}: file not found (tried "
                                f"{', '.join(str(c) for c in candidates)}) and no url")
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = cached.with_suffix(".part")
    req = urllib.request.Request(src["url"], headers={"User-Agent": "library-build/1"})
    with urllib.request.urlopen(req, timeout=60) as resp, tmp.open("wb") as out:
        shutil.copyfileobj(resp, out)
    _verify(tmp, src)
    tmp.replace(cached)
    return cached


def _verify(path: Path, src: dict) -> None:
    actual = sha256_of(path)
    if actual != src["sha256"].lower():
        raise ValueError(f"source {src['id']!r}: sha256 mismatch for {path}: "
                         f"expected {src['sha256']}, got {actual}")


def asset_path(src: dict) -> str | None:
    """Repo-relative path of the PDF as bundled in the app, or None.

    Explicit `asset_path` wins; otherwise a repo-relative `local_path` is
    used. A source that only exists in the download cache is not bundled.
    """
    if src.get("asset_path"):
        return src["asset_path"]
    lp = src.get("local_path")
    if lp and not Path(lp).is_absolute() and (REPO_ROOT / lp).is_file():
        return Path(lp).as_posix()
    return None
