"""Generate the review document for a guide step list (Issue #3).

For each phase, step and note it prints the title, the "Gör först"
dependencies, the condition, and for every source id the section title,
the page(s) and the verbatim passage text from the bundled library, so a
person can check the list against the documents without opening the PDFs.

Stdlib only. Run from anywhere:

    python3 -I tool/guide/make_review.py

Options: --steps, --library, --out (defaults: the SR 15 list, the bundled
library, tool/guide/review_steps_sr15.md).

The SK 16 checklist sections (SK16:4:14:xx) are long (up to ~30 000
characters), so for those the document shows the verbatim checkpoint
blocks named in EXCERPTS below. Every other section is shown in full.
"""

from __future__ import annotations

import argparse
import json
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# Long SK 16 sections: which checkpoint blocks support which step or note.
# Key: (step or note id, source id) -> checkpoint codes.
EXCERPTS: dict[tuple[str, str], list[str]] = {
    ("sr15.tomning", "SK16:4:14:01"): ["01a"],
    ("sr15.dorrar.ta-fram", "SK16:4:14:03"): ["03a"],
    ("sr15.dorrar.losa-delar", "SK16:4:14:03"): ["03ai", "03al", "03j"],
    ("sr15.dorrar.losa-delar", "SK16:4:14:25"): ["25a"],
    ("sr15.dorrar.splitterskydd", "SK16:4:14:03"): ["03am"],
    ("sr15.luftsluss", "SK16:4:14:02"): ["02c", "02f", "02g"],
    ("sr15.reservutgang", "SK16:4:14:08"): ["08e", "08g"],
    ("sr15.ventilation.aggregat", "SK16:4:14:13"): ["13c", "13d", "13m"],
    ("sr15.ventilation.aggregat", "SK16:4:14:25"): ["25a"],
    ("sr15.ventilation.tilluftskanal", "SK16:4:14:14"): ["14a", "14b"],
    ("sr15.ventilation.tilluftskanal", "SK16:4:14:25"): ["25a"],
    ("sr15.ventilation.overtrycksmatare", "SK16:4:14:15"): ["15a", "15b"],
    ("sr15.ventilation.skyddsplatar", "SK16:4:14:09"): ["09d", "09l"],
    ("sr15.ventilation.skyddsplatar", "SK16:4:14:25"): ["25a"],
    ("sr15.pelare", "SK16:4:14:11"): ["11a", "11b"],
    ("sr15.ovrig-utrustning", "SK16:4:14:25"): ["25a"],
    ("sr15.elcentral", "SK16:4:14:21"): ["21a", "21c"],
    ("sr15.vattenkarl", "SK16:4:14:19"): ["19b"],
    ("sr15.golvbrunn", "SK16:4:14:19"): ["19c", "19e"],
    ("sr15.golvbrunn", "SK16:4:14:18"): ["18f"],
    ("sr15.toalettutrymmen", "SK16:4:14:16"): ["16b", "16c"],
    ("sr15.not.ritning", "SK16:4:14:01"): ["01c"],
    ("beslut.overtrycksventiler", "SK16:4:14:25"): ["25a"],
    ("beslut.overtrycksventiler", "SK16:4:14:05"): ["05o", "05f"],
    ("fraga.fredsinredning-el", "SK16:4:14:21"): ["21c"],
    ("fraga.pelare-reservutgang", "SK16:4:14:11"): ["11a"],
    ("fraga.pelare-reservutgang", "SK16:4:14:08"): ["08g"],
}

# Deliberate decisions the reviewer should check: (id, heading, text, sources).
DECISIONS: list[tuple[str, str, str, list[str]]] = [
    (
        "beslut.overtrycksventiler",
        "Inget steg för att montera övertrycksventiler",
        "Punkten \"Montera utrustning …\" delas upp i flera steg, men inte i ett steg för "
        "övertrycksventilerna. SK 16 räknar \"monterade övertrycksventiler\" till den utrustning "
        "som ska vara monterad (25a), i skyddsrum typ 3 sitter de i luftslussen (05o), delarna "
        "mellan genomföring och ventil kan vara demonterade och förvaras då i förrådet (05f), och enligt SR 15 7:14 sitter de i genomföringar "
        "i luftslussens yttervägg. Ingen källa säger att de monteras vid iordningställandet, så ett "
        "sådant steg skulle lägga till ett krav. Noteringen om täthet (sr15.not.tathet) "
        "nämner att ventilerna öppnas vid övertryck.",
        ["SK16:4:14:25", "SK16:4:14:05", "SR15:7:14"],
    ),
]

# Open questions for the reviewer: (id, heading, text, sources).
OPEN_QUESTIONS: list[tuple[str, str, str, list[str]]] = [
    (
        "fraga.fredsinredning-el",
        "Ska \"Ta bort fredsinredningen\" få \"Gör först: Koppla bort elcentralen för fredsbruk\"?",
        "MCF0197 har ingen ordning mellan punkterna, och elcentralen kommer efter fredsinredningen "
        "i listan. SK 16 21c säger att installationer som ska demonteras ska ha en säkerhetsbrytare "
        "och en anvisning om hur den låses i frånslaget läge, och SR 15 7:31 att fasta "
        "elinstallationer på delar som tas bort ska kunna demonteras av personer utan fackkunskap. "
        "Säkerhetsbrytaren är inte samma sak som elcentralen för fredsbruk, så hänvisningen är "
        "inte tillagd. Granskaren avgör.",
        ["SK16:4:14:21", "SR15:7:31", "MCF0197:iordningstallande:elcentral"],
    ),
    (
        "fraga.ritning",
        "Ska iordningställanderitningen vara ett steg i stället för en notering?",
        "Stycket om ritningen står efter listan på s. 15, liksom styckena om täthet, avbrott och "
        "tips, och är därför en notering som visas överst i guiden. Som steg skulle det bryta "
        "dokumentordningen.",
        ["MCF0197:iordningstallande:ritning"],
    ),
    (
        "fraga.pelare-reservutgang",
        "Är \"Montera de monterbara pelarna\" och \"Montera betongelementen i reservutgången\" "
        "iordningställande och inte byggnadsändringar?",
        "Båda bygger på att delarna förvaras demonterade i skyddsrumsförrådet (SK 16 11a och 08g) "
        "och monteras enligt sina instruktioner. Skyddsregel 3 förbjuder instruktioner om "
        "byggnadsändringar.",
        ["SK16:4:14:11", "SK16:4:14:08"],
    ),
]

# Sections longer than this must have an entry in EXCERPTS.
FULL_TEXT_LIMIT = 4000

# MCF0197 sections that are deliberately not steps, with the reason.
NOT_STEPS: dict[str, str] = {
    "MCF0197:ansvar": "Bakgrund om ägarens ansvar, ingen åtgärd vid iordningställande.",
    "MCF0197:varfor-skyddsrum": "Bakgrund, ingen åtgärd.",
    "MCF0197:agarens-skyldigheter": "Ägarens skyldigheter i fredstid, ingen åtgärd vid iordningställande.",
    "MCF0197:skyltning": "Skyltning är ett krav i fredstid, inte ett moment i iordningställandet.",
    "MCF0197:fredsanvandning": "Regler för fredsanvändning. Själva tömningen är steget sr15.tomning.",
    "MCF0197:underhall": "Årligt underhåll i fredstid, inte iordningställande (fredstida beredskapskontroll ligger utanför PoC:n).",
    "MCF0197:utrustning": "Inledning till utrustningslistorna. Används inte som steg.",
    "MCF0197:utrustning:alla": "Utrustningslista, inte en åtgärd. Används som källa för villkor (\"Gäller när …\").",
    "MCF0197:utrustning:vissa": "Utrustningslista, inte en åtgärd. Används som källa för villkor (\"Gäller när …\").",
    "MCF0197:forvaring": "Förvaring i fredstid, ingen åtgärd vid iordningställande.",
    "MCF0197:andringar": "Gäller ändringar i byggnaden. Skyddsregel 3: inga instruktioner om byggnadsändringar.",
    "MCF0197:kontroll": "Myndighetens kontroll, ingen åtgärd för den som ställer i ordning.",
    "MCF0197:tillganglighet": "Skyldighet att göra skyddsrummet tillgängligt och en rutin för upplåsning som ordnas i förväg. Inget moment i listan på s. 14–15. Kan bli ett steg om granskaren vill.",
    "MCF0197:iordningstallande": "Inledning till listan \"Så här ställs skyddsrummet i ordning\". Varje punkt i listan är ett eget avsnitt och används som steg.",
    "MCF0197:avveckling": "Avveckling av skyddsrum, utanför iordningställandet.",
}

CODE_RE = re.compile(r"^\d\d[a-z]{1,2} ", re.M)


def checksum(data: object) -> str:
    """FNV-1a (32 bit) over the canonical JSON of the step list.

    Canonical: keys sorted, no whitespace, non-ASCII kept, UTF-8. The Dart
    test computes the same value, so a content change without a new review
    document fails the test, while a pure reformatting does not.
    """
    canonical = json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    h = 0x811C9DC5
    for b in canonical.encode("utf-8"):
        h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
    return f"{h:08x}"


def checkpoint(text: str, code: str) -> str:
    """The verbatim block of one SK 16 checkpoint, e.g. "03al"."""
    m = re.search(rf"^{re.escape(code)} ", text, re.M)
    if not m:
        raise SystemExit(f"Kontrollpunkt {code} hittades inte")
    nxt = CODE_RE.search(text, m.end())
    return text[m.start() : nxt.start() if nxt else len(text)].rstrip()


def pages(row: sqlite3.Row) -> str:
    start, end = row["page_start"], row["page_end"]
    pdf = f"PDF-sida {start}" if start == end else f"PDF-sidor {start}–{end}"
    ls, le = row["page_label_start"], row["page_label_end"]
    if ls is None:
        return pdf
    printed = f"tryckt sida {ls}" if ls == le or le is None else f"tryckta sidor {ls}–{le}"
    return f"{pdf} ({printed})"


def quote(text: str) -> str:
    lines = text.strip().split("\n")
    return "\n".join(">" if not line.strip() else f"> {line}" for line in lines)


class Library:
    def __init__(self, path: Path) -> None:
        self.db = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
        self.db.row_factory = sqlite3.Row

    def section(self, sid: str) -> sqlite3.Row:
        row = self.db.execute(
            "SELECT s.*, src.title AS source_title FROM sections s "
            "JOIN sources src ON src.id = s.source_id WHERE s.id = ?",
            (sid,),
        ).fetchone()
        if row is None:
            raise SystemExit(f"Okänt käll-id: {sid}")
        return row

    def manifest_version(self) -> str:
        row = self.db.execute(
            "SELECT value FROM manifest WHERE key = 'library_version'"
        ).fetchone()
        return json.loads(row["value"])

    def mcf_sections(self) -> list[sqlite3.Row]:
        return self.db.execute(
            "SELECT id, title FROM sections WHERE source_id = 'MCF0197' ORDER BY ordinal"
        ).fetchall()


def source_block(lib: Library, owner: str, sid: str, primary: bool) -> list[str]:
    row = lib.section(sid)
    label = " (primär källa)" if primary else ""
    out = [
        f"- **{sid}**{label} – {row['title']}  ",
        f"  {row['source_title']}, {pages(row)}",
        "",
    ]
    text = row["text"] or ""
    codes = EXCERPTS.get((owner, sid))
    if codes:
        out.append(f"  Utdrag, kontrollpunkt {', '.join(codes)} (ordagrant):")
        out.append("")
        for code in codes:
            out.append(indent(quote(checkpoint(text, code))))
            out.append("")
    elif len(text) > FULL_TEXT_LIMIT:
        raise SystemExit(f"{owner}: {sid} är lång ({len(text)} tecken) och saknar utdrag i EXCERPTS")
    elif text.strip():
        out.append(indent(quote(text)))
        out.append("")
    else:
        out.append("  (Avsnittet har ingen egen text.)")
        out.append("")
    return out


def indent(block: str) -> str:
    return "\n".join(f"  {line}" for line in block.split("\n"))


def build(steps_path: Path, library_path: Path) -> str:
    data = json.loads(steps_path.read_text(encoding="utf-8"))
    lib = Library(library_path)
    phases = sorted(data["phases"], key=lambda p: p["order"])
    steps = data["steps"]
    notes = data.get("notes", [])
    titles = {s["id"]: s["title"] for s in steps}
    rel_steps = steps_path.resolve().relative_to(ROOT) if steps_path.resolve().is_relative_to(ROOT) else steps_path

    unused_excerpts = set(EXCERPTS)
    out: list[str] = [
        f"# Granskning av steglistan för {data['edition']}",
        "",
        "Granskad av: ____________________  datum: ____________",
        "",
        f"- Steglista: `{rel_steps}`",
        f"- Steglistans version: {data['version']}",
        f"- Biblioteksversion: {data['libraryVersion']} (bibliotekets manifest: {lib.manifest_version()})",
        f"- Antal faser: {len(phases)}, steg: {len(steps)}, noteringar: {len(notes)}",
        f"- Kontrollsumma för steglistan: {checksum(data)}",
        "",
        "Genererad av `tool/guide/make_review.py`. Redigera inte för hand: ändra steglistan och kör",
        "`python3 -I tool/guide/make_review.py` igen.",
        "",
        "## Så granskar du",
        "",
        "Steglistan bygger på MCF0197, *Till dig som äger och ska underhålla ett skyddsrum*,",
        "avsnittet \"Så här ställs skyddsrummet i ordning\" (s. 14–15). Varje stegs första källa",
        "(primär källa) är en punkt i den listan. Steg som delar upp punkten \"Montera utrustning",
        "…\" har dessutom en mer specifik källa i SR 15 eller SK 16.",
        "",
        "Kontrollera för varje steg att",
        "",
        "1. de citerade texterna stöder steget, och att steget inte lägger till krav som inte står där,",
        "2. stegtexten inte säger att något är godkänt, säkert eller uppfyller kraven,",
        "3. steget inte är en instruktion om byggnadsändring,",
        "4. \"Gör först\" bara finns där källan anger en ordning eller det är fysiskt nödvändigt",
        "   (det är bara en hänvisning; steg låses aldrig),",
        "5. villkoret (\"Gäller när …\") stämmer med källan.",
        "",
        "Kryssa i rutan när steget är granskat. Skriv kommentarer direkt under steget.",
        "",
        "Sidnummer är PDF-sidor, med tryckt sida inom parentes när den skiljer sig.",
        "För de långa kontrollavsnitten i SK 16 (4:14:xx) visas bara de kontrollpunkter som",
        "stöder steget; hela avsnittet finns i PDF:en.",
        "",
    ]

    def note_blocks(phase_id: str | None) -> None:
        for n in notes:
            if n.get("phaseId") != phase_id:
                continue
            out.append(f"#### Notering `{n['id']}`: {n['title']}")
            out.append("")
            out.append("- [ ] Granskad")
            out.append("- Notering, inget steg: ingen bock och räknas inte som framsteg.")
            out.append("")
            for i, sid in enumerate(n["sourceIds"]):
                out.extend(source_block(lib, n["id"], sid, i == 0))
                unused_excerpts.discard((n["id"], sid))

    out.append("## Noteringar för hela guiden")
    out.append("")
    note_blocks(None)

    number = 0
    for p in phases:
        out.append(f"## Fas {p['order']}: {p['title']} (`{p['id']}`)")
        out.append("")
        note_blocks(p["id"])
        for s in sorted((s for s in steps if s["phaseId"] == p["id"]), key=lambda s: s["order"]):
            number += 1
            out.append(f"### Steg {number}. {s['title']}")
            out.append("")
            out.append(f"- [ ] Granskad")
            out.append(f"- Id: `{s['id']}`")
            deps = s.get("dependsOn", [])
            if deps:
                out.append("- Gör först: " + "; ".join(f"{titles[d]} (`{d}`)" for d in deps))
            else:
                out.append("- Gör först: –")
            cond = s.get("appliesTo")
            if cond:
                out.append(f"- Villkor: {cond['text']} (källa: {', '.join(cond['sourceIds'])})")
            out.append("")
            out.append("Källor:")
            out.append("")
            for i, sid in enumerate(s["sourceIds"]):
                out.extend(source_block(lib, s["id"], sid, i == 0))
                unused_excerpts.discard((s["id"], sid))
            if cond:
                out.append("Källa för villkoret:")
                out.append("")
                for sid in cond["sourceIds"]:
                    out.extend(source_block(lib, s["id"], sid, False))

    def topic_blocks(heading: str, items: list[tuple[str, str, str, list[str]]]) -> None:
        out.append(f"## {heading}")
        out.append("")
        for tid, title, text, sources in items:
            out.append(f"### {title}")
            out.append("")
            out.append("- [ ] Granskad")
            out.append(f"- Id: `{tid}`")
            out.append("")
            out.append(text)
            out.append("")
            out.append("Källor:")
            out.append("")
            for sid in sources:
                out.extend(source_block(lib, tid, sid, False))
                unused_excerpts.discard((tid, sid))

    topic_blocks("Medvetna beslut", DECISIONS)
    topic_blocks("Öppna frågor till granskaren", OPEN_QUESTIONS)

    used = {sid for s in steps for sid in s["sourceIds"]}
    used |= {sid for s in steps if s.get("appliesTo") for sid in s["appliesTo"]["sourceIds"]}
    used |= {sid for n in notes for sid in n["sourceIds"]}
    out.append("## Avsnitt i MCF0197 som inte är steg")
    out.append("")
    out.append("| Avsnitt | Rubrik | Varför inget steg |")
    out.append("|---|---|---|")
    for row in lib.mcf_sections():
        if row["id"] in used and row["id"] not in NOT_STEPS:
            continue
        reason = NOT_STEPS.get(row["id"], "**Saknar motivering – granska.**")
        title = row["title"].replace("|", "\\|")
        out.append(f"| `{row['id']}` | {title} | {reason} |")
    out.append("")
    if unused_excerpts:
        raise SystemExit(f"EXCERPTS har poster som inte används: {sorted(unused_excerpts)}")
    return "\n".join(out)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--steps", type=Path, default=ROOT / "assets/guide/steps_sr15.json")
    ap.add_argument("--library", type=Path, default=ROOT / "assets/library/library.sqlite")
    ap.add_argument("--out", type=Path, default=ROOT / "tool/guide/review_steps_sr15.md")
    args = ap.parse_args(argv)
    text = build(args.steps, args.library)
    args.out.write_text(text, encoding="utf-8")
    print(f"Skrev {args.out}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
