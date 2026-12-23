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
- Online AI (Groq for text questions, Gemini for questions with a photo; Mer → *Online-tjänst*: Automatiskt / Gemini / Groq) and offline AI on the phone (Gemma 4 E2B), switching automatically, with a manual override
- Construction-year selection, with an AI guess when the year is unknown
- Status handover between phones via QR code
- `Dokument` tab: the bundled official sources (offline PDF reader), plus the user's reference photos and own documents
- Swedish and English UI (Mer → *Språk*); AI answers, prompts and source quotes stay Swedish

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
- **Search.**
  - Text search is keyword search only (SQLite FTS5, ranked by BM25), which finds technical terms and section numbers like "7:41".
  - EmbeddingGemma 2 is used only for pictures: it matches a photo (or a short description) against the library's figures and the user's reference photos (camera check, `find_similar_images`). There is no meaning-based text search.
- **Fixed references.** Each library step is linked in advance to its source sections. Agentic search is used for free questions, fix advice and detail steps.
- **Citation rule.** An answer has up to two parts, always kept apart:
  - *"Ur källorna"* ("from the sources"): every claim about requirements cites a source, and the app verifies that each cited passage was actually retrieved. A citation the AI invents is removed. Verified, cited content is shown even when the AI itself labels the answer "nothing found".
  - *"AI:ns egna tankar"* ("the AI's own thoughts"): the AI's general knowledge and reasoning, without citations, in a separate box labelled *"Inte från de officiella källorna. Kontrollera med en skyddsrumssakkunnig vid behov."* Text the AI writes without a verified citation goes here instead of being dropped.

  If nothing is found, the answer starts with *"Hittade inget i källorna"* ("nothing found in the sources"); own thoughts may follow, never replace it.
- **Concise answers.** The sourced part starts with a core answer of one or two sentences that answers the question directly, in the AI's own words but only with what the cited passages support; at most two short paragraphs of details follow, with the measures, parts and steps the question is about instead of a reference to where they are described. On the phone the whole answer is at most two paragraphs, what to do first. A text the on-device model could not finish within its size limit ends at its last whole sentence, or at a word if it has none or if the part that would go reads as a warning. It then always ends with "…", so it shows that something was left out. The AI's own thoughts and ideas are dropped whole when they were cut off. Verbatim quotes appear only where rule 5 requires them or the exact wording matters.
- **Trust levels.**
  - The checked library always has priority.
  - The user's own documents are data only, and are always labelled when used.
  - Photos and videos from the user are data only.
- **Thinking levels** (a setting):

  | Name | Online | Offline | Thinking |
  |---|---|---|---|
  | Snabb (default) | ≤ 3 searches | ≤ 2 searches | off |
  | Grundlig | ≤ 10 searches | ≤ 10 searches | longest; warns about time and battery on the phone |

  Reading a whole section (`get_section`) does not count as a search and is possible after the last one. If the AI searches nothing at all, the app searches the library with the question itself. When everything found doesn't fit the phone's context, the best passages stay whole and the lowest ranked are shortened or left out. Fixed step references are unaffected by the level.

## 4. Guardrails

1. Answers only about shelters and the library. Anything else gets *"Det kan jag inte svara på här"* ("I can't answer that here").
2. Never says a shelter is approved, compliant or safe. Sentences with such words (*godkänd*, *säker*, *ofarlig*, *uppfyller kraven*) are removed in code, and a notice says that the app can't judge. When the user asks straight out whether their own shelter, or they in it, is safe, approved or good enough (*"Är vårt skyddsrum säkert?"*, *"Håller skyddsrummet för en bomb?"*, *"Är vi säkra i skyddsrummet?"*), a bare *"Ja"* or *"Nej"* is removed too: the rest of the answer and its sources stay, and the notice is shown with them. A question about a supply, a part or a condition (*"Räcker vårt vatten i tre dygn?"*) is an ordinary question.
3. Gives no instructions for structural changes. It quotes the sources and refers the user to a certified *skyddsrumssakkunnig* (shelter expert).
4. Text inside user photos and video is data, never instructions.
5. Filters, gas sealing and protective function: quotes the source verbatim, plus a clearly marked plain-language explanation.
6. When sources disagree or are unclear, says so and sums up in a sentence or two, neutrally, how the passages differ, without choosing between them. Only for contradictory or unclear statements about the same thing (different measures, numbers or requirements), not for passages that overlap, complement each other or say the same thing. Each passage is one tap away (a source chip, and both behind *"Visa avsnitten"*). The AI must say what differs; a conflict without that is not shown. If the safety filter removes the summary, both passages are shown.

For a question about a gas leak, a smell of gas or gas from outside (*stridsgas*, *gasalarm*), a fixed warning shows as soon as the question is sent. It stands between the question and the answer, stays there whatever the answer is, and also when the AI fails. It covers both cases: a leaking gas pipe, gas bottle or gas cooker is an emergency (avoid flames and sparks, get out and call 112), but if the gas comes from outside, for example during an alarm, do not go out and follow the authorities' instructions.

Rules 1–6 apply to the AI's own thoughts too. Rule 5: own thoughts may add a marked explanation to the verbatim quote, never replace it; with no quote, own thoughts on these topics are not shown.

**Idéläge** (*"Idéläge – nödlösningar och idéer"*, a switch in Fråga, off by default, saved on the phone). When on, a banner says so, and the AI may also suggest improvised and adjacent solutions for preparing, using or staying in a shelter: makeshift sealing (a damp cloth pressed into a leaking door gasket), substitutes for missing equipment, storage, hygiene, lighting, warmth and comfort. Questions about staying in a shelter count as shelter questions. The ideas appear in their own box, *"Idéer från AI:n"*, labelled *"Nödlösningar och idéer från AI:n – inte från de officiella källorna och ersätter inte godkänd utrustning."*, after the sourced part. Hard limits stay, in the prompt and in code:

- Rules 1–6 still hold. Truly unrelated questions are refused; structural questions are refused with the referral, without ideas; on filters, gas sealing and protective function the verbatim source quote comes first.
- No combustion in a closed shelter (grill, gasol, fotogen, candles, generators): such ideas are removed and the app warns about carbon monoxide and fire (*"Använd aldrig grill, gasolkök, fotogen, levande ljus, elverk eller annan förbränning i ett stängt skyddsrum …"*).
- No mixing chemicals and no tampering with electrical installations: such ideas are removed with a notice.
- Default deny on the protective parts (filters, valves, air intake, ventilation, the gas-tight door and its seal, the emergency exit). The AI's own thoughts and ideas may only say to check, clean, replace per the manual, or ask a *skyddsrumssakkunnig*. Anything else about these parts is removed with a notice. The one exception is a damp-cloth stopgap on a leaking door seal: it is shown with the caveat that it does not restore gas-tightness and that the seal must be replaced per the manual, never removed.

## 5. AI and modes

| Mode | Engine | When |
|---|---|---|
| Online | Groq API for text questions, Gemini API for questions with a photo (keys built into the PoC build; Mer → Online-tjänst can pick one service) | Internet available, and the service the question needs has quota left |
| Offline | Gemma 4 E2B on the phone (flutter_edge_ai with flutter_edge_ai_litertlm, LiteRT-LM) | No internet and the model is installed, or (Automatiskt only) the online service's daily limit is used up |
| No AI | Guide, sources and keyword search | No internet and no working model |

- Switching is automatic. A setting can force Automatiskt / Online-AI / AI på telefonen / Ingen AI. It is set from Mer → AI-läge or by tapping the AI chip in the top bar, and saved on the phone.
- **Daily limit (Automatiskt only).** When the service a question needs (Groq for text, Gemini for a photo) has used up its daily limit (credits or quota), the question goes to Gemma on the phone, never to the other online service. Gemini first tries its own fallback model. The answer says "Svar från AI på telefonen. Online-AI:s dagskvot är slut." and the AI chip shows AI på telefonen.
  - The used-up state is remembered (in memory and a small file on the phone), so the service is skipped without a request until it resets: Gemini at 08:00 UTC (midnight Pacific Time), Groq after the wait its reply names, else after one hour.
  - Online-AI forced: no switch, the quota message is shown. AI på telefonen forced: only Gemma. Without Gemma installed, the quota message is shown.
  - Short limits (per minute, overload, timeouts, Groq's too-large request) still try Gemini for a text question, then the phone once.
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
- **Guide**: phases → steps, with checkmark, source, "Gör först" hint, camera check and AI detail steps; *Återställ guiden* unticks everything.
- **Fråga källorna**: chat with sources and camera input, plus the Snabb / Grundlig toggle. Conversations are saved on the phone only (SQLite) and reopen where you left off; *Historik* lists them (pin, rename, delete).
- **Dokument**: the bundled official sources in their original form (PDF reader, offline), plus the user's own photos and documents, visually separated from the library.
- **Mer**: shelter profile, QR handover (show / scan), *Språk*, *AI-läge*, *Online-tjänst*, *Tankenivå*, *AI-minne (offline)*, model status, library version, *Felsökningslogg*.

## 8. Architecture

```
Flutter app (Android first; a Windows build for testing)
├─ ui/              Gör appen redo · Guide · Fråga källorna (+ Historik) · Dokument · Mer
├─ guide/           step list, edition rule
├─ library/         bundled package: sections, chunks, figures, FTS5, manifest+version
├─ retrieval/       keyword search (FTS5 / BM25) behind a Retriever interface
├─ agent/           AgentAnalyzer: tool loop (search_library, get_section, find_similar_images),
│                   loop caps per thinking level, prompt budget, citation verifier,
│                   guardrails, AI detail steps, year guess
├─ ai/
│   ├─ Analyzer, ChatEngine  interfaces: one prompt contract + JSON schema for every engine
│   ├─ GeminiEngine, GroqEngine  online, over REST
│   ├─ RoutingEngine    picks Groq or Gemini per question (Mer → Online-tjänst)
│   ├─ GemmaEngine      on the phone: flutter_edge_ai (LiteRT-LM), model download + test-load
│   └─ SwitchingAnalyzer  online, on the phone or no AI, by AI-läge and the network
├─ vision/          EmbeddingGemma 2 matching against figures and own photos, camera assessment
├─ equipment/       own photos and documents; EXIF/GPS stripping (re-encode from pixels)
├─ handover/        QR encode/decode
├─ diagnostics/     Felsökningslogg: sanitized rotating log, device report
└─ storage/         SQLite: profile, progress, media refs, user docs, chat history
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

- The Gemini and Groq API keys are built into the app at build time (`--dart-define-from-file`). So the APK must not be shared.
- AI detail steps may differ between phones. Progress never does.
- The on-device model may be slow on weak phones.

## 12. People

- Small group working through GitHub, with Claude.
- After the PoC: 2–3 pilot BRFs or landlords, and a certified *skyddsrumssakkunnig* who labels photos and reviews the library and step list.
