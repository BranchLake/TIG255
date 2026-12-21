# First GitHub issues (PoC)

Ordered by the build order in the README. Each issue is a demonstrable slice.

---

## 1. Project setup: Flutter Android app skeleton
**Labels:** setup
- Flutter project, Android target, Swedish strings only
- Tabs: Guide · Fråga källorna · Utrustning · Mer, plus a first-launch *Gör appen redo* screen
- SQLite storage layer (profile, progress, media refs, user docs)
- CI: build and run tests on every PR

**Done when:** the app builds in CI, installs on a test phone and shows the empty tabs.

**Later changed:** the app is now Swedish and English: every UI text goes through `tr()`, chosen under Mer → Språk, Swedish by default. AI answers, prompts and source quotes stay Swedish. The Utrustning tab became **Dokument** (see #12).

---

## 2. Library package format + first edition
**Labels:** library
- Define the package: manifest (version, edition, year range), sections with ids (e.g. `SR15:7:41`), chunks, figures/images with captions, FTS5 index, vectors
- One-off script to build the package for **one edition** from the source PDFs
- Bundle the package in the app; show the library version under *Mer*

**Done when:** the app opens offline, shows the library version, and any section can be opened by id.

---

## 3. Step list for one edition
**Labels:** guide, library
- Structured step list (phases → steps), with each step linked to its source section ids and optional "Gör först" dependencies
- Reviewed by a person against the documents

**Done when:** every step has at least one valid source id, verified by an automatic check.

---

## 4. Guide screen (offline, no AI)
**Labels:** guide, ui
- Phases and steps in document order, with checkmarks stored locally
- Source link opens the quoted passage
- "Gör först: …" hint, never locking
- Progress per phase

**Done when:** the whole edition can be followed and ticked in flight mode.

---

## 5. Hybrid retrieval
**Labels:** retrieval
- FTS5 keyword search (section numbers like "7:41" must hit)
- Vector search with EmbeddingGemma 2 (text first; images in #9)
- Merge and rank results; return the passage, section id and library version

**Done when:** 10 hand-written queries return the expected section in the top 5.

**Later changed:** text search stayed keyword only (FTS5 / BM25, `KeywordSearch`). EmbeddingGemma 2 is used only to match photos and figures (#9), not for text.

---

## 6. Agent loop + citations + guardrails (Gemini online)
**Labels:** agent, ai
- `Analyzer` interface and `GeminiAnalyzer` (built-in key, PoC only)
- Tools: `search_library`, `get_section`
- Loop caps: Snabb ≤ 3, Grundlig ≤ 10 searches
- Citation verifier: drop any claim whose cited passage wasn't retrieved; otherwise answer "Hittade inget i källorna"
- Guardrails 1–6 from the README, with tests for each
- *Fråga källorna* chat UI, with sources shown under each answer

**Done when:** 10 test questions get correct references, and guardrail tests pass.

**Later changed:** the agent loop is `AgentAnalyzer` over a `ChatEngine`. Online, `RoutingEngine` sends text questions to Groq (`GroqEngine`) and questions with a photo to Gemini (`GeminiEngine`); Mer → Online-tjänst can pick one service. Both keys are built in (PoC only).

---

## 7. On-device AI: Gemma 4 E2B + EmbeddingGemma 2
**Labels:** ai, offline
- Model download prompt on Wi-Fi at app open (when the model is missing)
- Background test-load; on failure, fall back to No AI with a clear message
- Warning on low-RAM phones; offline loop caps (Snabb ≤ 2, Grundlig ≤ 10 + thinking, with a time/battery warning)
- Automatic mode switching, plus a manual setting in *Mer*

**Done when:** the same 10 questions are answered offline with correct references, and pulling the network mid-session switches modes without errors.

---

## 8. AI detail steps
**Labels:** guide, agent
- "Visa detaljer" on a library step generates sub-steps through the agent
- Marked *AI-genererad detalj*; every sub-step cites a source or is hidden; never contradicts library steps
- Sub-steps have no checkmarks that count toward progress

**Done when:** detail steps render with citations, and steps without a source are filtered out (tested).

---

## 9. Camera check against library images
**Labels:** camera, retrieval, ai
- Capture photo/video in the app; strip EXIF/GPS; sample frames from video
- Image embeddings → match against library figures
- Analyzer gets photo + matched figures + related text → assessment
- Show the matched library image; only the person ticks the step
- Available on guide steps and in *Fråga källorna*

**Done when:** on test photos, the door, ventilation unit, filter and overpressure valve are matched to the right library figure.

---

## 10. Construction year + AI guess
**Labels:** guide, ai
- *Gör appen redo*: enter the year → edition chosen by a fixed rule
- "Vet inte": photo-based guess with 2–3 ranges marked Hög / Medel / Låg, each with its evidence; the user chooses
- Steps that differ between candidate editions are flagged

**Done when:** a chosen year always maps to the same edition, and the guess screen shows evidence for each range.

---

## 11. QR handover
**Labels:** handover
- Show a QR code with `{libraryVersion, edition, steps:[{id, doneAt}]}`
- Scan to import; warn if the library version differs
- Only library steps are included

**Done when:** phone B shows the same progress as phone A after a scan.

---

## 12. Utrustning page
**Labels:** equipment, ui
- Reference photos (captured in the app) used as extra examples in camera checks
- User's own documents (optional), labelled as user content, used as data only, always below the library in priority

**Done when:** an answer that uses a user document is visibly labelled as such.

**Later changed:** the Utrustning page became the **Dokument** tab, with two folders: *Officiella källor* (the bundled sources in an offline PDF reader) and *Mina dokument och bilder* (the user's photos and documents).

---

## 13. PoC field test
**Labels:** test
- Mid-range Android phone, one real shelter
- Run the three PoC criteria from the README; collect the photos as the first test set

**Done when:** all three criteria pass, or the gaps are written up as new issues.
