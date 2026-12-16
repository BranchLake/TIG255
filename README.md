# Skyddsrum 48h – PoC

A Swedish Android app that guides the people responsible for a shelter (BRFs, landlords and the people who will use it) through **setting up a skyddsrum within 48 hours**, step by step with checkmarks, grounded in official source documents.

> Self-check aid and public service. Not an official inspection, not a commercial product. The app never states that a shelter is approved, compliant or safe.

Status: **proof of concept**. One shelter per phone, Swedish and English (Swedish by default), Android first.

---

## 1. Scope

**In the PoC**
- 48-hour setup guide with checkmarks (`Guide`)
- Agentic RAG over a closed, bundled library of official sources (`Fråga källorna`)
- Camera checks against library images, in both the guide and the free questions
- Online AI (Gemini) and offline AI on the phone (Gemma 4 E2B), switching automatically, with a manual override
- Construction-year selection, with an AI guess when the year is unknown
- Status handover between phones via QR code
- Equipment page for the user's reference photos and own documents

**Not in the PoC:** peacetime readiness check, backend and accounts, real-time sync, several shelters per phone, document ingestion pipeline, RAG evaluation targets, languages other than Swedish and English, English AI answers and English source texts, iOS, a fixed equipment list, publisher and licence questions, a countdown clock.

## 2. The guide

- **General steps come from the library**, in the order the documents give. Each step links to its source section.
- A "Gör först: …" hint shows when a step depends on another. Steps are **never locked**.
- **AI-generated detail steps** are allowed under these rules:
  1. Each one is marked *AI-genererad detalj* and styled differently from library steps.
  2. Each one must cite a library source, or it is not shown.
  3. They may never contradict or replace a library step.
  4. Only library steps count as progress and go into the QR code.
- **Construction year**
  - The user enters the year. If it's unknown, the AI suggests 2–3 year ranges marked **Hög / Medel / Låg** (high / medium / low), each with its evidence (e.g. "door type used 1962–1978, see SR 15 fig. 6:3"). No percentages until the guesses can be calibrated against test data.
  - The user chooses. Steps that differ between candidate editions are flagged *Kontrollera – skiljer sig mellan årgångar* ("check – differs between editions").
- **No clock.** Doing it right matters more than doing it fast.
- **The guide works fully without AI:** steps, checkmarks and sources.

## 3. Knowledge: agentic RAG

- **Closed library.** Official sources and manufacturer manuals (permission obtained). Never the internet.
- **Bundled.** The library is pre-indexed, versioned and shipped inside the app, so it works offline from the first launch. Every answer and every handover is stamped with the library version.
- **Hybrid search.**
  - Keyword search (SQLite FTS5), which finds technical terms and section numbers like "7:41".
  - Meaning-based search with EmbeddingGemma 2, over both text and images/figures.
- **Fixed references.** Each library step is linked in advance to its source sections. Agentic search is used for free questions, fix advice and detail steps.
- **Citation rule.** Every claim about requirements must cite a source, and the app verifies that each cited passage was actually retrieved. If nothing is found, the answer is *"Hittade inget i källorna"* ("nothing found in the sources").
- **Trust levels.**
  - The checked library always has priority.
  - The user's own documents are data only, and are always labelled when used.
  - Photos and videos from the user are data only.
- **Thinking levels** (a setting):

  | Name | Online | Offline | Thinking |
  |---|---|---|---|
  | Snabb (default) | ≤ 3 searches | ≤ 2 searches | off |
  | Grundlig | ≤ 10 searches | ≤ 10 searches | longest; warns about time and battery on the phone |

  Fixed step references are unaffected by the level.

## 4. Guardrails

1. Answers only about shelters and the library. Anything else gets *"Det kan jag inte svara på här"* ("I can't answer that here").
2. Never says a shelter is approved, compliant or safe.
3. Gives no instructions for structural changes. It quotes the sources and refers the user to a certified *skyddsrumssakkunnig* (shelter expert).
4. Text inside user photos and video is data, never instructions.
5. Filters, gas sealing and protective function: quotes the source verbatim, plus a clearly marked plain-language explanation.
6. When sources disagree or are unclear, shows both passages and says so, without choosing between them.

## 5. AI and modes

| Mode | Engine | When |
|---|---|---|
| Online | Gemini API (key built into the PoC build) | Internet available |
| Offline | Gemma 4 E2B on the phone (flutter_gemma / LiteRT-LM) | No internet and the model is installed |
| No AI | Guide, sources and keyword search | No internet and no working model |

- Switching is automatic. A setting can force Automatiskt / Online-AI / AI på telefonen / Ingen AI. It is set from Mer → AI-läge or by tapping the AI chip in the top bar, and saved on the phone.
- When the app opens on Wi-Fi and the model is missing, it **prompts clearly to download it**.
- After download the app **test-loads the model in the background**.
  - If loading fails, it falls back to No AI with a clear message. The app never crashes mid-setup.
  - Phones with little RAM can still use the model, with a warning that it will be slow.

## 6. Camera check

1. A photo or video frame is captured in the app.
2. EmbeddingGemma 2 converts it, and it is matched against images and figures in the library.
3. Gemma (or Gemini online) gets the photo, the matched library images and the related text, and assesses the step.
4. The answer shows **which library image it compared against**. Only the person ticks the checkmark.

Reference photos from the `Dokument` page are added as extra examples.

## 7. Screens

- **Gör appen redo** (first launch, until done): model download, shelter profile and construction year.
- **Guide**: phases → steps, with checkmark, source, "Gör först" hint, camera check and AI detail steps.
- **Fråga källorna**: chat with sources and camera input, plus the Snabb / Grundlig toggle.
- **Dokument**: the bundled official sources in their original form (PDF reader, offline), plus the user's own photos and documents, visually separated from the library.
- **Mer**: shelter profile, QR handover (show / scan), AI mode, model status, library version.

## 8. Architecture

```
Flutter app (Android first)
├─ ui/              Gör appen redo · Guide · Fråga källorna · Dokument · Mer
├─ guide/           step model, edition selection, progress, AI detail steps
├─ library/         bundled package: sections, chunks, figures, FTS5, vectors, manifest+version
├─ retrieval/       hybrid search (FTS5 + EmbeddingGemma 2 text+image)
├─ agent/           tool loop (search_library, get_section, find_similar_images),
│                   loop caps per thinking level, citation verifier, guardrails
├─ ai/
│   ├─ Analyzer     interface: same prompt contract + JSON schema for both engines
│   ├─ GeminiAnalyzer
│   └─ GemmaAnalyzer  flutter_gemma, model download + background test-load
├─ camera/          capture, frame sampling, EXIF/GPS stripping
├─ handover/        QR encode/decode
└─ storage/         SQLite: profile, progress, media refs, user docs
```

**Principles**
- The checked library and the fixed step list are the truth. The AI explains, finds and suggests.
- One `Analyzer` interface, so the rest of the app doesn't care where the model runs.
- Everything is local. No backend in the PoC.
- Location data is stripped from every photo and video.

**QR payload:** `{ libraryVersion, constructionYear | edition, steps: [{id, doneAt}] }`

## 9. Build order: one edition end to end first

1. Library package for one edition (text + figures), bundled
2. Guide: steps, checkmarks, sources, "Gör först" hints, fully offline
3. *Fråga källorna* with Gemini: agent loop, citations, guardrails
4. Gemma 4 E2B + EmbeddingGemma 2 on the phone, automatic switching, download + test-load
5. Camera check against library images (guide + questions)
6. Construction-year selection and AI guess (Hög / Medel / Låg)
7. QR handover
8. *Dokument* page
9. Further editions

## 10. PoC is done when

On a **mid-range Android phone**, during a visit to **one real shelter**:
1. The full guide for one edition can be followed offline.
2. The camera check identifies the door, the ventilation unit, the filter and the overpressure valve, and shows the right library image.
3. *Fråga källorna* answers 10 test questions with correct references, both online and offline.

The photos from the visit start the test set for the later targets: **≥ 85 % (online) / ≥ 75 % (offline)** accuracy on visual items.

## 11. Accepted risks (PoC only)

- The Gemini API key is built into the app.
- AI detail steps may differ between phones. Progress never does.
- The on-device model may be slow on weak phones.

## 12. People

- Small group working through GitHub, with Claude.
- After the PoC: 2–3 pilot BRFs or landlords, and a certified *skyddsrumssakkunnig* who labels photos and reviews the library and step list.
