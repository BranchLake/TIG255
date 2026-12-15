#!/usr/bin/env python3
"""Build the bundled library package from the sources listed in sources.json.

    tool/library/.venv/bin/python -I tool/library/build.py

Writes assets/library/library.sqlite, assets/library/manifest.json and
assets/library/figures/*. See tool/library/README.md.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

# With `python -I` the script directory is not on sys.path.
sys.path.insert(0, str(Path(__file__).resolve().parent))

from libbuild import sources as srcmod  # noqa: E402
from libbuild.chunking import chunk_lines  # noqa: E402
from libbuild.extract import extract_lines, page_count  # noqa: E402
from libbuild.figures import find_figures, refine_captions, render_figures  # noqa: E402
from libbuild.html_source import build_html_source  # noqa: E402
from libbuild.model import ParseContext, find_heading  # noqa: E402
from libbuild.package import FTS_TOKENIZER, SCHEMA_VERSION, write_package  # noqa: E402
from libbuild.parsers import PARSERS  # noqa: E402

DEFAULT_CONFIG = srcmod.LIBRARY_DIR / "sources.json"
DEFAULT_OUT = srcmod.REPO_ROOT / "assets" / "library"


def make_label_fn(src: dict):
    spec = src.get("page_labels") or {}
    offset = spec.get("offset", 0)
    first = spec.get("from", 1)

    def label(page: int) -> str | None:
        if page < first:
            return None
        return str(page + offset)
    return label


def differing(label: str | None, page: int) -> str | None:
    return label if label is not None and label != str(page) else None


def build_source(src: dict, path: Path, fig_dir: Path, ordinal_start: int, seq_start: int,
                 warnings: list[str]):
    prefix = src.get("id_prefix", src["id"])
    ext_cfg = src.get("extract", {})
    lines, _ = extract_lines(path, ext_cfg)
    label = make_label_fn(src)
    parser_cfg = src["parser"]
    ctx = ParseContext(source_id=src["id"], lines=lines, cfg=parser_cfg,
                       extract=lambda c: extract_lines(path, {**ext_cfg, **c})[0],
                       page_label=label)
    raw = PARSERS[parser_cfg["module"]](ctx)
    warnings.extend(ctx.warnings)
    raw.sort(key=lambda s: s.heading_line)
    keys = [s.key for s in raw]
    if len(set(keys)) != len(keys):
        raise ValueError(f"{src['id']}: duplicate section keys")

    sections, chunks = [], []
    seq = seq_start
    bounds: list[tuple[int, int, str]] = []  # (first line, end line, section id)
    for i, s in enumerate(raw):
        end = raw[i + 1].heading_line if i + 1 < len(raw) else len(lines)
        body = lines[s.body_start:end]
        sid = f"{prefix}:{s.key}"
        p_start = lines[s.heading_line].page
        p_end = body[-1].page if body else p_start
        sections.append({
            "id": sid, "source_id": src["id"], "number": s.number, "title": s.title,
            "level": s.level,
            "parent_id": f"{prefix}:{s.parent_key}" if s.parent_key else None,
            "ordinal": ordinal_start + i, "page_start": p_start, "page_end": p_end,
            "page_label_start": differing(label(p_start), p_start),
            "page_label_end": differing(label(p_end), p_end),
            "text": "\n".join(x.text for x in body),
        })
        bounds.append((s.heading_line, end, sid))
        for c in chunk_lines(body):
            seq += 1
            chunks.append({
                "seq": seq, "id": f"{sid}#{c.ordinal}", "section_id": sid,
                "ordinal": c.ordinal, "page_start": c.page_start, "page_end": c.page_end,
                "page_label_start": differing(label(c.page_start), c.page_start),
                "page_label_end": differing(label(c.page_end), c.page_end),
                "text": c.text,
            })

    def section_at(line_idx: int) -> str | None:
        for first, end, sid in bounds:
            if first <= line_idx < end:
                return sid
        return None

    figs = find_figures(lines, src.get("figures", {}))
    refine_captions(path, figs, lambda m: warnings.append(f"{src['id']}: {m}"))
    for f in figs:
        if f.line is None:  # explicit figure: locate its caption text
            hit = find_heading(lines, 0, f.caption or "", {f.page}, max_lines=4)
            f.line = hit[0] if hit else next(
                (i for i, x in enumerate(lines) if x.page >= f.page), len(lines) - 1)
    for f in [f for f in figs if section_at(f.line) is None]:
        warnings.append(f"{src['id']}: {f.key} on page {f.page} is outside every section")
        figs.remove(f)
    fig_cfg = src.get("figures", {})
    render_figures(path, figs, ext_cfg.get("margins_pt", {}), fig_dir, prefix,
                   fig_cfg.get("dpi", 110), warnings.append, fig_cfg.get("stop_text", []))
    figures = [{
        "id": f"{prefix}:{f.key}", "source_id": src["id"], "section_id": section_at(f.line),
        "kind": f.kind, "number": f.number, "label": f.label or None, "caption": f.caption,
        "page": f.page, "page_label": differing(label(f.page), f.page),
        "image_path": f"figures/{f.image_path}" if f.image_path else None,
        "image_width": f.width, "image_height": f.height,
    } for f in figs]
    return sections, chunks, figures


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    ap.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    ap.add_argument("--source-dir", type=Path, default=None,
                    help="directory to look for source PDFs by file name")
    ap.add_argument("--build-date", default=None,
                    help="YYYY-MM-DD; default: $SOURCE_DATE_EPOCH or today (UTC)")
    args = ap.parse_args(argv)

    cfg = srcmod.load_config(args.config)
    if args.build_date:
        build_date = args.build_date
    elif os.environ.get("SOURCE_DATE_EPOCH"):
        build_date = dt.datetime.fromtimestamp(int(os.environ["SOURCE_DATE_EPOCH"]),
                                               dt.timezone.utc).date().isoformat()
    else:
        build_date = dt.datetime.now(dt.timezone.utc).date().isoformat()

    warnings: list[str] = []
    all_sections, all_chunks, all_figures, source_rows = [], [], [], []
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        fig_dir = tmp_dir / "figures"
        for src in cfg["sources"]:
            path = srcmod.locate(src, args.source_dir)
            print(f"[{src['id']}] {path}")
            is_html = src.get("type", "pdf") == "html"
            builder = build_html_source if is_html else build_source
            secs, chs, figs = builder(src, path, fig_dir, len(all_sections) + 1,
                                      len(all_chunks), warnings)
            all_sections += secs
            all_chunks += chs
            all_figures += figs
            source_rows.append({
                "id": src["id"], "title": src["title"], "publisher": src["publisher"],
                "publication_number": src.get("publication_number"),
                "issue": src.get("issue"), "year": src["year"],
                "role": "edition" if src.get("edition") else "supporting",
                "edition_id": src.get("edition"), "url": src.get("url"),
                "asset_path": None if is_html else srcmod.asset_path(src), "sha256": src["sha256"].lower(),
                "page_count": 1 if is_html else page_count(path),
                "kind": "web" if is_html else "pdf", "id_prefix": src.get("id_prefix", src["id"]),
                "id_scheme": src.get("id_scheme"),
            })
            print(f"  {len(secs)} sections, {len(chs)} chunks, {len(figs)} figures/tables "
                  f"({sum(1 for f in figs if f['image_path'])} images)")

        editions = [{
            "id": e["id"], "title": e["title"], "issue": e.get("issue"), "year": e.get("year"),
            "shelter_type": e.get("shelter_type"),
            "construction_year_from": e.get("construction_year_from"),
            "construction_year_to": e.get("construction_year_to"), "basis": e.get("basis"),
        } for e in cfg.get("editions", [])]
        manifest = {
            "library_version": cfg["library"]["version"],
            "schema_version": SCHEMA_VERSION,
            "build_date": build_date,
            "language": "sv",
            "editions": editions,
            "sources": [{k: s[k] for k in ("id", "title", "publisher", "publication_number",
                                           "issue", "year", "role", "edition_id", "url",
                                           "asset_path", "sha256", "page_count", "id_prefix", "kind")}
                        for s in source_rows],
            "fts_tokenizer": FTS_TOKENIZER,
            "counts": {"sections": len(all_sections), "chunks": len(all_chunks),
                       "figures": len(all_figures),
                       "figure_images": sum(1 for f in all_figures if f["image_path"])},
            "vectors": {"status": "empty", "planned_model": "EmbeddingGemma 2"},
        }
        write_package(tmp_dir / "library.sqlite", manifest, editions, source_rows,
                      all_sections, all_chunks, all_figures)
        (tmp_dir / "manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

        out = args.out
        out.mkdir(parents=True, exist_ok=True)
        for name in ("library.sqlite", "manifest.json"):
            shutil.copyfile(tmp_dir / name, out / name)
        if (out / "figures").exists():
            shutil.rmtree(out / "figures")
        if fig_dir.exists():
            shutil.copytree(fig_dir, out / "figures")

    for w in warnings:
        print(f"WARNING: {w}", file=sys.stderr)
    size = sum(p.stat().st_size for p in args.out.rglob("*") if p.is_file())
    print(f"Wrote {args.out} ({size / 1e6:.1f} MB), library {manifest['library_version']}, "
          f"{len(warnings)} warnings")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
