# Design decisions (Shelter / Skyddsrum 48h)

## 1. Purpose and how to read it

`README.md` is the spec: it says **what** the app does. This file records **why**: the choices made from the start of the project (2026-12-14) to 2026-12-23, what was rejected, and who pushed for each choice.

- Commit hashes point to the change where a choice first appears. They are all on `main` unless marked *(unmerged)*.
- **Who drove it:** Kalle is the project owner. Most of his commits were written by "the AI team" (Claude agents: teamlead, developer, tester, documenter) from his instructions. Tage and the other teammates committed their own work.
- **[I]** marks a reason that is inferred and not written down anywhere.

---

## 2. The grill-me session (project start, before 2026-12-14)

At the start, Kalle ran a **"grill-me" interview** as a claude.ai chat: an AI asked him hard questions in **6 rounds**, and each question came with the AI's own recommendation, which he could accept with "yes" or override. Between rounds the AI checked facts (fine-tuning, the 2026 rules, the models). It ended with a summary of the plan, Kalle's "yes, it matches", and the `README.md` and `ISSUES.md` (13 issues in build order) that became commit `06958c2` "Issues and readme" (2026-12-14).

### The questions, round by round

Kalle's answers are condensed; quotes are his words.

**Round 1: who and what**
- Target group (AI: private households) → **BRFs and other owners, such as landlords**.
- Market and language (AI: Sweden, Swedish only) → "First MVP swedish and english only" (narrowed to Swedish in round 2).
- Core job (AI: peacetime check, 48-hour guide later) → he answered about fine-tuning instead: "I want to finetune the model from official sources". Re-asked in round 3.
- Offline AI (AI: cloud only, Gemma later) → **No:** online and offline in the MVP, switching automatically, with a setting.
- Who builds it → "Me and a small group of people via github working together with claudes".
- Privacy, legal position → strip GPS from photos and videos; "It's a selfaid, nothing official."
- Success (AI: 20 shelters, ≥ 85 % accuracy, 50 % return) → only the accuracy target.

**Fact check before round 2:** Gemini can't be fine-tuned through the Gemini API; Gemma 4 can, and runs on the phone. Fine-tuning on text doesn't teach photo recognition. The rules changed in 2026 (MCF is now the authority).

**Round 2: agentic RAG.** Kalle added a requirement: **agentic RAG** over the official documents bundled in the app. The AI pushed back that a fully agentic loop is slow and unreliable on a 2B model, and proposed fixed step-to-source links plus agentic search only where it helps.
- RAG only, no fine-tuning → yes, from sources "provided by us, not from the internet"; used for references, free questions and fix advice.
- Fixed links + agentic search → yes, "but with safety guardrails that are strict, the main focus is to easier digest the source material for the users".
- Search caps (offline 2, online 5) → add a user setting for maximum thinking.
- A pre-indexed, versioned, bundled library, and hybrid search FTS5 + EmbeddingGemma 2 → yes.
- Verified citations, else *"Hittade inget i källorna"* → yes: "A made-up reference is worse than no answer."
- English answers → skip: "the MVP will only be swedish this run".

**Round 3: scope**
- Peacetime check or 48-hour guide → **only the 48-hour setup guide with checkmarks.**
- Flutter + flutter_gemma, pilot customers, a *skyddsrumssakkunnig* labelling photos → yes.
- Backend, organisations and roles, offline queue, subscription → all no: "one view to rule them all"; "this is a public service not a commercial product".
- Six guardrails → all yes, except rule 4: **official documents may be data and instructions; users' photos and videos are data only.**
- Four thinking levels → **two, Snabb and Grundlig.**
- Users' own documents → yes, to describe their own equipment. Ingestion pipeline, RAG target, language files → not now.

**Round 4: the guide**
- Fixed step list from the documents → yes, but "the model might need to figure out what year's instructions it should reference".
- Optional camera check, only the person ticks → yes; the guide never waits for the AI.
- Online key (AI: the developer's own key) → **built into the app**: "it's only a proof of concept in this stage".
- Status shared by QR code at shift handover → yes.
- 48-hour countdown → **no**: "adding a clock could be stressful, better that the work is correct instead of rushed".
- Residents' section; publisher, licence, WCAG → no.
- Trust levels → yes; the library always wins, and the user's documents are labelled.
- Equipment list → **no fixed list**; photos taken in the app come first.

**Round 5: details**
- Construction year → the user enters it; if unknown, the AI guesses the likeliest years "with respective accuracy".
- Detail steps may be generated; camera matches library figures; document order and *Gör först* hints, no locking; Android first → yes.
- Model only on ≥ 8 GB phones → **no**: warn on low RAM; "a slow model is better then nothing".

**Round 6: final**
- Year guess as **Hög / Medel / Låg** ranges with evidence, no percentages; AI detail steps marked, cited, never counted; background test-load → yes.
- Several shelters per phone → **no, one shelter, one phone.**
- Tabs Guide / Fråga källorna / Utrustning / Mer, plus *Gör appen redo* → yes, with **the camera in both the checklist and the questions**.
- Build order and the PoC done criteria → yes.

### Where Kalle overrode the AI's recommendation

| AI recommended | Kalle chose |
|---|---|
| Private households | BRFs and landlords |
| Cloud-only MVP, Gemma later | Online and offline, switching automatically |
| Peacetime readiness check | The 48-hour setup guide |
| Fine-tuning *(his own first idea)* | Agentic RAG; the AI showed fine-tuning wouldn't work |
| Supabase backend | No backend |
| Organisations and roles | One view for everyone |
| Offline queue | None |
| Subscription | A public service |
| Four thinking levels | Two: Snabb and Grundlig |
| The developer's own key | Key built into the app |
| 48-hour countdown | No clock |
| Separate residents' section | One group |
| Several shelters per phone | One shelter, one phone |
| AI only on ≥ 8 GB RAM | AI for everyone, with a warning |
| Fixed equipment list | No list; own photos and documents |
| All documents are data only | Official documents may instruct; user photos and videos are data only |

### Decisions by area

Why and Rejected come from the transcript. **[I]** marks the few reasons that are inferred.

| Area | Decision | Why | Rejected |
|---|---|---|---|
| Purpose | A 48-hour setup guide with checkmarks for BRFs, landlords and the people using the shelter. | Make the sources easy to digest. | Private households; a peacetime check. |
| Role | A self-check aid and public service; never "approved, compliant or safe". | "a selfaid, nothing official"; not commercial. | Subscription; publisher and licence questions. |
| Scope | PoC: one shelter per phone, one view for everyone. | "one view to rule them all". | Organisations and roles; a residents' section; several shelters. |
| Language | Swedish only for the MVP. | "the MVP will only be swedish this run". | English answers; language files *(changed later, see section 5)*. |
| Knowledge | Agentic RAG over a closed, bundled, versioned library. | Sources "provided by us, not from the internet", offline. | Fine-tuning; web search; a fully agentic loop on a 2B model. |
| Search | Hybrid FTS5 + EmbeddingGemma 2; fixed step links, agentic search for free questions, fix advice and detail steps. | The AI's hybrid proposal, accepted with strict guardrails. | Fully agentic search. |
| Citations | Verified citations, else *"Hittade inget i källorna"*. | "A made-up reference is worse than no answer." | Trusting the model's citations. |
| Guardrails | Six rules (README §4); trust levels with the library first. | Strict guardrails; users must see what came from their documents. | Treating official documents as data only. |
| Thinking | Snabb and Grundlig. | Users pick how hard the AI thinks. | Four levels; fixed caps. |
| Guide | Fixed steps in document order, *Gör först* hints, never locked; AI detail steps marked, cited, never counted; no clock. | The guide never waits for the AI; a clock "could be stressful". | A countdown. |
| Year | User enters it; else Hög / Medel / Låg ranges with evidence. | No test data to calibrate percentages. | Percentages. |
| AI | Online Gemini, offline Gemma 4 E2B, automatic switching, manual override. | Online and offline in the MVP. | Cloud only; an offline queue. |
| Key | Built into the app. | "only a proof of concept". | Offline only; the developer's key; a backend. |
| Model setup | Prompt the download on Wi-Fi, test-load in the background, warn on low RAM. | "a slow model is better then nothing". | A ≥ 8 GB RAM gate. |
| Camera | Match library figures, the AI assesses, show the image, only the person ticks; in the guide and the questions. | Photos from the app are the top priority. | — |
| Equipment | Optional page for own photos and documents. | Helps the AI recognise the user's equipment. | A fixed equipment list. |
| Handover | QR code with status only. | Shift handover without a server. | A backend and sync. |
| Privacy | Strip GPS from photos and videos. | Accepted as recommended. [I] Shelter locations are sensitive. | — |
| Success | PoC done criteria; ≥ 85 % / ≥ 75 % accuracy as targets. | No test data yet. | 20 shelters, return rates, a RAG target. |

---

## 3. Timeline

| Date | Milestone | Commits |
|---|---|---|
| 2026-12-04 | Repository created | `ef6b78e` |
| 2026-12-10 | Tage's first prototype: app skeleton, AI chat, camera, model download | `d0e0551`, `5bbcdaa`, `6f96856`, `d443aa2` |
| 2026-12-14 | Grill-me outcome: README and ISSUES | `06958c2` |
| 2026-12-14 | Agent team, Figma, screenshot tests; SQLite and CI; official source PDFs added (Tage) | `14ab623`, `8639e6e`, `c009b5c` |
| 2026-12-15 | Library and step list v2, Guide, agent core, Gemma, detail steps, year guess, QR, camera check, chat | `9cf82d9`, `25a9d50`, `d2b63eb`, `72f56a2`, `3524873`, `7597c86`, `c172d79` |
| 2026-12-15 | Dokument tab, Gemma prompt budget, AI-minne, Gemini fallback (Tage), AI-mode picker (a teammate) | `c2b8867`, `000c3fa`, `956070e`, `4178598` |
| 2026-12-16 | Groq (Tage), own thoughts and Idéläge, chat history and log, Online-tjänst, Återställ guiden, Windows build, Swedish + English (Tage) | `6222b1f`, `328bd2f`, `9809150`, `18758bb`, `bdb658e`, `6687185`, `93d3521` |
| 2026-12-16 | `wild-and-crazy` design rounds *(unmerged)* | `92fd963` … `92520f6` |
| 2026-12-17 | Kamerakoll model fix, local AI on Windows, context compaction (all Tage), Snabb / Grundlig banner (a teammate) | `b2dbee4`, `19b467c`, `8b9482e`, `b0b42b6` |
| 2026-12-20 | Quota auto-switch on `fix-ai-auto-switch`, merged to `main` by fast-forward, with this file and the spec fixes; commits now linked to Kalle's GitHub account | `924f510`, `6041c22` |
| 2026-12-20 | Video and scan analysis (**Skanna skyddsrummet**) on branch `Analays`, three developers in parallel; tested in unit, widget and screenshot tests, then **verified by Kalle on his phone** | `a54eefd`, `34063b4` *(on `Analays`)* |
| 2026-12-20 | Clearer **Koppla till steg** picker in Dokument, and the PDF reader's fast-scroll handle and **Gå till sida**, both on `Analays` *(passed by the tester)* | — |
| 2026-12-20 | `Analays` (the scan, the step picker and the PDF reader) is being merged to `main` | — |
| 2026-12-20 | GUI polish on `gui-polish`: motion and haptics when ticking steps, a phase-complete moment, gliding progress bars, 12 dp between buttons, the AI chip's ripple; passed by the tester and merged to `main` (PR #5) | `6428c6a`, `40a7dcb` |
| 2026-12-21 | GUI polish round 2 on `page-and-chat-motion`: page and tab transitions, and motion in the Fråga chat (gliding scroll, answers that fade in, typing dots, a busy send button) *(passed by the tester; not yet committed)* | — |
| 2026-12-23 | Fråga answers on `harness`: fuller answers from Gemma on the phone, a gas warning, and no bare yes or no on whether your shelter is safe *(passed by the tester)* | `9b6b71f` |
| 2026-12-24 | The gas warning shows as soon as the question is sent, also when the AI fails, on `harness` *(widget tests; not yet tried on a phone)* | — |

---

## 4. Decisions by area

### Process and the agent team

- **Four agents: teamlead, developer, tester, documenter.** The teamlead plans and runs at most 3 developers at once. The tester returns PASS or FAIL, with at most 3 rounds per slice. The documenter runs after a PASS. *Why:* Kalle asked for subagents and parallel developers; the cap of 3 is because the Mac has 8 GB of RAM. `14ab623`, Kalle.
- **Screenshot tests instead of the emulator.** Every screen renders as a phone PNG in `flutter test screenshot_test`. A device is used only for native code. *Why:* the emulator takes 10+ minutes to boot on the 8 GB Intel Mac. *Rejected:* emulator-driven UI checks. `14ab623`, Kalle.
- **Machine setup in `CLAUDE.local.md`**, which is not committed. *Why:* the agent files hard-coded one machine. `27a1af6` *(unmerged)*, a teammate.
- **Feature docs** in `docs/features/`, written in English and quoting the Swedish UI. `313e027`, Kalle.
- **CI** runs analyze, tests and a debug APK on every PR and push. `8639e6e`, Kalle.
- **Parallel developers with their own files and interfaces.** For the scan feature, three developers worked at once: one on the engine, one on the screen, one on the saver. Each owned its own files and coded against its own small interface, and one integration step joined the parts. *Why:* speed; at most 3 because the Mac has 8 GB of RAM. Branch `Analays`, being merged to `main` on 2026-12-20, Kalle.

### Branches and merging

- **One topic per branch, from `main`.** Some went through pull requests (#2–#4), others were merged directly.
- **Merge `main` into the feature branch first**, and translate any new texts during that merge (`0877faf`, `debc365`).
- **A branch goes to `main` only after Kalle has tested the APK on his own phone.** *Why:* a real phone over the emulator.
- **Colleagues' branches are left alone** by the AI team.
- **Commits are linked to Kalle's GitHub account through his GitHub noreply address**, which keeps his email private. *Why:* GitHub's email-privacy setting blocked pushes made with his personal email. From `924f510`, 2026-12-20.
- **The AI's commits keep a "Co-Authored-By: Claude" line**, so it stays visible which commits the AI team wrote.
- **Branch names are kept as Kalle writes them**, for example `Analays` for the scan work.
- **The step picker and the PDF reader went on `Analays` too**, on top of the scan, instead of their own branches. The whole branch is being merged to `main` on 2026-12-20, after Kalle verified the scan on his phone. Kalle, 2026-12-20.

### Scope and spec

- **The checklist comes from SR 15 and SK16** (step list v2), with a review document and a checksum test. `9cf82d9`, Kalle.
- **The MCF web page "Utrustning för skyddsrum" is in the library** (version 2026.12.1). Web sources are cited without page numbers. `000c3fa`, Kalle.
- **Unchanged since the grill-me session:** the six guardrails, the closed library, no backend, no clock, Android first, the 48-hour idea, and the PoC done criteria.

### Language

- **Swedish only** at first (`8d16139`), then **Swedish and English** (`93d3521`, `a8ffd76`, Tage).
  - Every UI text goes through `tr('svenska', 'English')`. The language is chosen under **Mer → Språk** (More → Language), never from the phone's locale. Swedish is the default.
  - **AI answers, prompts and source quotes stay Swedish** in both languages. *Why:* the sources are Swedish, and the citation check compares Swedish text.
  - Guide steps carry `titleEn` / `textEn`. Numbers follow the language (`2,6 GB` / `2.6 GB`).
  - Safety notices are translated only when shown (`debc365`), so the guardrail code still matches Swedish text.

### UI, Figma and design

- **Figma is the source of truth for screens; the README wins on product rules.** `14ab623`, Kalle. Kalle: "replace all the current code if needed, it was only a quick mockup."
- **Utrustning became Dokument**, with two folders: **Officiella källor** (Official sources) and **Mina dokument och bilder** (My documents and pictures), plus an offline PDF reader. *Why:* users need the original documents next to their own files. `c2b8867`, `3e2db57`, Kalle.
- **The model card in Mer became actionable** (download, or pick the model file). *Why:* Kalle found it had low affordance, and there is no server to host the model. `1957028`, Kalle.
- **Återställ guiden** (Reset the guide): a red button with a confirmation, which keeps the profile, photos and documents. `bdb658e`, a teammate.
- **Snabb / Grundlig banner** on the Fråga page, closable and not saved. `b0b42b6`, a teammate.
- **A clearer "Koppla till steg" picker** in **Dokument → Mina dokument och bilder**. *Why:* Kalle found that the options weren't visually distinct and didn't feel clickable, and that a tap gave no feedback. Now: the photo's menu has an icon per entry, with **Ta bort** in red below a line; the picker puts **Ingen koppling** ("Fotot hör inte till något steg") first, then a heading **Steg i guiden** and one row per step, each with an icon, a line between the rows and a round selector; the current link is highlighted; a tap closes the dialog and a SnackBar confirms **Kopplad till: …** or **Kopplingen togs bort**. Branch `Analays`, Kalle, 2026-12-20. User guide: [Documents](features/documents.md).
- **A fast-scroll handle and "Gå till sida" in the PDF reader.** *Why:* Kalle: long PDFs (SK 16 has 176 pages) needed quick scrolling and a way to jump straight to a page, "like one of those sidebar things that the user can grab". Now: a handle on the right edge (**Snabbläddring**, on PDFs with 4 or more pages) that moves through the whole document in one drag, turns blue while held and shows a bubble **Sida N av M**; and a bottom bar with first page, **Sida N av M** (opens **Gå till sida**, with a number keyboard and checked input) and last page. A jump resets the zoom to the page width. Branch `Analays`, Kalle, 2026-12-20. User guide: [Reading a PDF](features/pdf-reader.md).
  - It works around two problems in pdfx 2.11.1 on Android: its pinch viewer's `jumpToPage` goes to the page *after* the one asked for, so the app jumps with a zero-length `animateToPage` instead; and its page counter lags one scroll event behind, so the app reads the page from the visible pages.
- **Figma was not checked for the step picker and the PDF reader.** *Why:* the Figma plan's limit on MCP calls had been reached. Both follow the Material conventions and the app's theme instead; neither has a Figma frame yet. 2026-12-20.
- ***(Unmerged)* own design system** with light and low-glare dark themes, and a **Utseende** (Appearance) setting. `7892c62`, dark mode by Tage `06b1fcc`; on branch `new-gui-design`.
- ***(Unmerged)* `wild-and-crazy`**: Kalle asked for "a complete new design, same features, high affordance", saying the AI could "hallucinate only on this branch". Four rounds: **Skyddsrumsskylt**, **Stigen**, **Översikt**, **Fasljus**. *Why it stays unmerged:* not recorded; [I] it is an exploration. Two teammate branches build on it: **Hem** as the opening screen (`558af9d`, branch `hemskarm`) and `stepbystepguide`.

### GUI polish: motion, button spacing and the AI chip

Branch `gui-polish`, from `main`, 2026-12-20, Kalle. Passed by the tester and merged to `main` (PR #5, `40a7dcb`); not yet tried on a phone.

- **The complaint.** Kalle: the GUI "feels static and unresponsive, not so satisfying". An audit found exactly **one animation and one haptic in the whole app**, both in the PDF reader's fast-scroll handle. Real jank was minor: the sqlite reads run synchronously on the UI isolate. That is noted, not fixed.
- **Two skills, installed and used:**
  - `wondelai/skills@microinteractions`: design guidance on triggers, feedback and "signature moments".
  - `MADTeacher/mad-agents-skills@flutter-animations`: implementation patterns, the controller lifecycle, and reduced motion.
  - They live in `.agents/skills/`, are linked from `.claude/skills/`, and are recorded in `skills-lock.json`. Both were read before use. They give guidance only; no scripts from them run.
  - The official Flutter skill (`flutter/agent-plugins@flutter-animation`) was listed in the registry but no longer exists in Flutter's repo, so the MADTeacher one replaced it.
- **A shared motion toolkit** in `lib/ui/motion/`: one set of durations and curves (`motion.dart`), reduced motion (`reduced_motion.dart`), haptics (`haptics.dart`), a gliding progress bar and count (`animated_progress.dart`), and a scale pop (`pop.dart`). *Why:* one rhythm for the whole app, instead of a new duration per screen.
- **Ticking a guide step** gives a light selection haptic. The checkbox pops to 1.2× (200 ms), the title fades to grey and gets its strikethrough halfway through, and the **N av M klara** count and the phase's progress bar glide to the new value (the bar takes 350 ms, easeOutCubic).
- **Unticking is quiet:** no haptic, no message.
- **Ticking the last step of a phase** is the one bigger moment: a medium haptic instead, a SnackBar **Fasen är klar. Alla steg är bockade.** ("Phase complete. All steps are ticked.", 3 s) and a check badge that pops in (400 ms, with a small overshoot). It fires only when the phase *becomes* complete, never when a complete phase is reopened. The message says only that the steps are ticked, never that the shelter is ready or approved (the guardrails).
- **Feedback stays proportionate.** *Why:* the microinteractions guidance: a small tick for a small action, a bigger moment only for a finished phase, and nothing for undoing.
- **All progress bars glide:** the guide, the phase page, the model download (in set-up and in Mer), Skanna and Kamerakoll.
- **The phone's "remove animations" setting** (Android: *Ta bort animationer*) makes every change instant. The haptics stay; they follow the phone's own vibration setting.
- **Button spacing.** Kalle saw buttons touching: in **Dokument → Mina dokument och bilder**, **Ta foto**, **Välj från galleriet** and **Skanna** had their outlines on the same pixel line. *Cause:* the theme makes buttons full width, so they stack, and the `Wrap`s and dialogs had no run spacing. *Fix:* one shared `buttonSpacing = 12` dp in `lib/ui/theme.dart`, used in Mina dokument (the buttons and its dialogs), the Historik dialogs, Felsökningslogg, the **Skanna QR-kod** preview, **Gissa byggåret**, Kamerakoll (**Ta foto** / **Välj bild**), the AI model card in Mer, and Skanna (**Skanna igen** / **Klar**). A screenshot test checks the gaps, also at 360 dp with text scale 1.5.
- **The AI chip's ripple.** An outer `GestureDetector` swallowed the tap, so the chip showed no ripple. Now one `InkWell` covers the whole 48 dp strip, the ripple is clipped to the chip's outline, and a tap gives a selection haptic. Taps from a screen reader don't vibrate.
- **Kamerakoll's GUI may change again.** The earlier freeze on Kamerakoll only applied while the Skanna feature was being built (Kalle: he didn't want the two to clash). Now its GUI may change; its logic stays the same.
- **Tage's `new-gui-design` was deliberately not merged** into this work. Kalle expects it not to reach `main`, so the polish was built on `main`.
- **Not in Figma:** the progress bar and the check badge on the phase page. The Figma MCP call limit had been reached, so they follow Material and the app's theme.
- **Only a phone can judge** the strength of the haptics and how smooth the motion feels.
- **Not yet done** (the next rounds from the audit):
  - ~~page and tab transitions~~: done in round 2, below;
  - ~~motion in the chat: answers sliding in, typing dots, a busy state on the send button~~: done in round 2, below;
  - skeleton loading;
  - success feedback after a QR handover;
  - the synchronous sqlite reads (jank).

### GUI polish, round 2: page and tab transitions, chat motion

Branch `page-and-chat-motion`, from `main` after the `gui-polish` merge, 2026-12-21, Kalle ("do the page transitions and chat motion"). Passed by the tester; not yet tried on a phone, and not yet committed. It builds on the motion toolkit from round 1 (`lib/ui/motion/`) and adds four pieces to it: `page_transitions.dart`, `fade_through.dart`, `reveal.dart` (`Reveal`, `RevealSwitcher`, `EntranceReveal`) and `typing_dots.dart`.

**A. Page and tab transitions**

- **Every page change on Android fades forwards.** The new page fades and slides in from the side while the old one fades back: Material 3's "fade forwards", as in Android 16. It is set once in the theme (`ShelterPageTransitionsBuilder`, which extends Flutter's `PredictiveBackPageTransitionsBuilder`), so every page uses it and no screen needs its own code. Only the length is ours: 300 ms instead of Flutter's 450 ms. *Why:* the code calls it "a little shorter and calmer". *Why Flutter's own transition and not a custom slide:* it is what Android itself does, and it already knows how to follow a predictive back gesture, so that can be switched on later without new code. [I] A full-width slide on every page felt heavier than a reference app needs.
- **Tabs fade through.** On **Guide · Fråga · Dokument · Mer** the new tab fades in and grows from 96 % to full size over 220 ms; the old one disappears at once. The title in the top bar cross-fades. *Why a fade and not a slide:* the four tabs are peers, not steps forward or back, and Material's guidance is a fade through for that. [I] A sideways slide would suggest an order between them.
- **Tab state is kept exactly as before.** It is still an `IndexedStack`: typed chat text, the scroll position and an open PDF survive a switch. Hidden tabs are not painted and their animations are paused. *Why:* the earlier behaviour was right; the motion must not cost it. This is also why only the incoming tab animates: every tab stays mounted, and only the chosen one is painted.
- **A selection vibration only on a real change.** Tapping the tab you are on does nothing: no vibration, no fade. *Why:* the round 1 rule, feedback in proportion to what happened.
- **Predictive back is deferred.** The page does not yet follow the finger during Android's back gesture, because `AndroidManifest.xml` lacks `android:enableOnBackInvokedCallback="true"`. Back still works, with the normal transition. *Why deferred:* switching it on changes how the system back gesture reaches every page, and it needs a check on a phone with the camera pages and the PDF reader before it is trusted. The transition is already built for it, so it is a one-line change once checked.

**B. Chat motion in Fråga**

- **Never yank the reader down.** New content glides into view (300 ms), but only when the reader is at the bottom (within 72 dp) or has just sent a question. If they have scrolled up to read an earlier answer, the list stays where it is, and a scroll by hand stops any glide that is under way. A saved conversation opens at its end at once, with no animation. *Why:* an answer can take minutes (Grundlig); a jump while someone is reading the last one would lose their place. Before, the chat jumped to the end every time.
- **New questions and answers fade in once.** A new turn fades and slides up 12 dp (250 ms); the answer or an error cross-fades in over the thinking row. Saved turns, and turns the list builds again when scrolling, never replay. *Why:* the motion says "this is new"; replaying it on old content would say nothing and distract.
- **Typing dots instead of a spinner.** The thinking row shows three dots that pulse in turn next to **Söker i källorna …**. *Why:* [I] the dots are the familiar chat sign that the other side is composing a reply, they are calmer than a spinner for a wait that can last minutes, and the round progress ring is now used by the send button. The dots are decorative; the text stays for screen readers.
- **A busy send button.** A light vibration on a real send, none for an empty question. While an answer is on its way the button is disabled and its arrow turns into a small progress ring; its colour fades between enabled and disabled. *Why:* before, the button looked ready while an answer was coming, and a second tap was silently ignored; now the button itself shows that the app is busy and cannot send twice.
- **No cancel button was added.** There was no way to cancel a question before, and this round did not add one. *Why:* this round was about motion and feedback, not new behaviour. [I] A real cancel would also have to stop the request in the online and the on-device AI, which is more than a button.
- **Banners slide open and closed** (the height animates while it fades): the Snabb/Grundlig banner, the Idéläge banner, the "AI not available" banner and the photo row above the text field. *Why:* before, they popped in and pushed the conversation down in one frame.
- **Reduced motion.** With the phone's *Ta bort animationer* every piece is instant: page and tab changes, the glide, the fades, the banners. The dots stand still, and the send button shows an hourglass instead of a spinning ring (a spinning ring is motion too). The vibrations remain.
- **Accessibility caveat:** a new turn is missing from the screen reader for its 250 ms fade, then it reads as before.
- **Not in Figma:** the transitions and the chat motion are not in the wireframes; they follow Material's motion guidance and the round 1 toolkit.
- **Only a phone can judge** how the transitions and the glide feel, and whether the vibrations are the right strength.
- **Still not done** (from the round 1 audit): skeleton loading, success feedback after a QR handover, the synchronous sqlite reads (jank), and predictive back.

### AI answers: fuller Gemma answers, the safety filter and the gas notice

Branch `harness`, 2026-12-23, `9b6b71f`, Kalle. Passed by the tester. User guide: [Ask the sources](features/ask.md).

**Fuller answers from Gemma**

- **The complaint.** Kalle found the answers too vague, most of all offline.
- **The causes** were not only the 200-character cap per paragraph. Source texts were cut before Gemma saw them, and wordy prompts and settings competed for a small context (4 096 tokens) and output limit (1 024 tokens).
- **What changed:**
  - a shorter rule text and answer instruction for the phone, asking for measures, parts and steps instead of "see the rules";
  - the two best passages stay whole; lower ranked ones are shortened or left out. A shortened source ends with " …" in what the AI gets;
  - room is kept for a second search, reading a whole section does not use up a search, and if the AI searches nothing the app searches with the question itself;
  - at most two paragraphs of 410 characters, instead of three of 200. A text that still hits its limit ends at a whole sentence, or at a word, followed by " …", instead of stopping mid-word. *Why at a word sometimes:* the part that would go may be a warning. Cut own thoughts and ideas are dropped, and a cut quote is completed from the source.
- **Measured with a free offline check, without a model:** 31 test questions, 26 of them with 75 key facts in all. Facts that reach the phone's answer prompt went from 59 to 66, and with two searches from 39 to 66. Online it was 67 before and after.
- **Not yet tested with real Gemma.** The check shows that more facts reach the model, not that its answers are better.

**The safety filter**

- **Rejected:** a much broader filter for "your shelter is safe" claims. It was built and then removed. It recognised wording, so testing kept finding new ways around it, and widening it removed correct answers and warnings (44 of 72 test statements, chosen close to its patterns).
- **Chosen:** the existing filter, plus one small rule: to a short, direct question about one's own shelter (**Är vårt skyddsrum säkert?**), a bare "Ja" or "Nej" is removed. The rest of the answer and its sources stay, with the notice that the app can't judge.
- **A parity test** (`test/agent/main_parity_test.dart`) compares with what `main` showed, so that warnings and ordinary answers are not lost.
- **Known gaps:**
  - safety claims in unusual wording can still get through, for example "Alla i huset är då skyddade." or "Svaret är ja.";
  - 68 tests are marked skipped as "Known gap, same as main";
  - the existing filter also removes 5 of the 75 facts when they appear in answers, because it reacts to words such as "godkänd", for example "Kärlen ska vara godkända för förvaring av livsmedel". The offline check therefore allows up to 5.

**The gas notice**

- **A red warning between the question and the answer** for questions about a gas leak, a smell of gas or gas from outside, in the app's language.
- **Fixed text, not written by the AI,** so that emergency advice is the same on the phone and online, whatever the answer is. It is triggered by the wording of the question, so it can miss unusual phrasings.
- **At once, not with the answer** (changed 2026-12-24). At first it came inside the answer card, so it was missing when the AI failed, and with Grundlig on the phone it could take minutes. Now it shows when the question is sent and doesn't move when the answer or an error arrives. A long answer to such a question does not scroll the chat down, since that would hide the warning. Without any AI no question can be sent, so there is still no warning then.
- **Two cases, two pieces of advice.** For a leaking pipe, bottle or cooker the source of the gas is inside: avoid flames and sparks, get out and call 112. For gas from outside, for example during an alarm, going out is wrong: stay in and follow the authorities' instructions. The notice states both, because the app can't tell from a question which one it is.

### Storage and the library

- **SQLite with FTS5** for everything local. `8639e6e`, Kalle.
- **A bundled, versioned library**, copied to app storage and read-only. Its version is stamped on answers and handovers. `25a9d50`, Kalle.
- **Chat history** (schema v2): **Historik** with **Fäst/Lossa** (Pin/Unpin), rename and delete. Photos are deleted with their conversation. `9809150`, Kalle.

### Knowledge, RAG and citations

- **Agentic RAG over keyword search** (FTS5/BM25, section numbers like "7:41", Swedish suffix trimming). EmbeddingGemma is used for the figures, not for text search. `25a9d50`, `333093a`, `7597c86`, Kalle.
- **Citation verifier:** only retrieved passages can be cited. `72f56a2`, Kalle.
- **Verified, cited content beats the model's own "nothing found" label.** *Why:* trusting that label caused the 2026-12-16 bug where almost every question was refused. `328bd2f`, Kalle.
- ***(Unmerged)* plain step-by-step answers**: the app asks back about the filter or valve type first. `9c5944a`, a teammate, branch `fraga-svar`.

### Guardrails, own thoughts and Idéläge

- **Two answer parts:** *"Ur källorna"* (From the sources) and *"AI:ns egna tankar"* (The AI's own thoughts), the latter in a separate box with a caveat. *Why:* uncited text used to be dropped silently. *Rejected:* dropping everything uncited. `328bd2f`, Kalle.
- **Idéläge** (Idea mode): a switch, off by default and saved on the phone, that allows improvised solutions such as the damp-cloth door seal. Hard limits are in code: default deny on filters, valves, air intake, ventilation, the gas-tight door and the emergency exit; no combustion (with a carbon monoxide warning); no chemicals or electrical work. The tester failed it twice before it passed. `328bd2f`, Kalle.
- **Structural questions are refused.** Drilling into a shelter wall is refused; drilling outside it is allowed. `333093a`, Kalle.

### AI engines and switching

- **Gemini over REST with a JSON schema.** `72f56a2`, Kalle.
- **Gemini fallback:** on HTTP 5xx, retry once and then switch to `gemini-3.5-flash`; on a timeout, switch straight away; keep the fallback for 5 minutes. *Why:* `gemini-3.8-flash` often answered 503. `956070e`, Tage.
- **Groq (`openai/gpt-oss-120b`) for text.** *Why:* Kalle asked for research on free APIs. No Groq model accepts images. `6222b1f`, Tage.
- **Online-tjänst** (Online service): **Automatiskt / Gemini / Groq**. The saved choice is never changed silently, and a red warning shows if its key is missing. `18758bb`, a teammate.
- **AI-läge picker** from the AI chip: unavailable choices are greyed out with a reason. Offline, Automatiskt never reports Online-AI. `4178598`, a teammate.
- **Daily-limit switch to the phone (quota auto-switch).** Kalle: Groq "if only text prompts, gemini if picture is included and only on the auto setting, if the setting is set to local AI then only use local AI". `924f510`, merged to `main` in `6041c22`, Kalle, 2026-12-20.
  - In **Automatiskt** (Automatic), text questions go to Groq and questions with a photo go to Gemini.
  - When the service a question needs has used up its **daily limit**, the question goes to Gemma on the phone, never to the other online service. The answer then says *"Svar från AI på telefonen. Online-AI:s dagskvot är slut."* (Answer from the AI on the phone. The online AI's daily quota is used up.)
  - The used-up state is remembered in memory and in `ai_quota.json` on the phone, so the service is skipped without a request until it resets: Gemini at 08:00 UTC; Groq after the wait Groq names in its reply, otherwise after 1 hour.
  - With **Online-AI** forced, the app shows the quota message instead of switching. With **AI på telefonen** (AI on the phone) forced, it uses Gemma only. Offline, online is never tried.
  - **Per-minute limits** still go Groq → Gemini → the phone. A Groq 413 "Request too large" (tokens per minute) now also goes on to Gemini.
  - *Rejected:* "always switch to the next service", and "online services only".
  - *Unverified:* the real 429 bodies from Groq and Gemini when a daily limit runs out have not been seen yet, so the detection is not checked against them.

### On-device Gemma budgets

- **Gemma 4 E2B through `flutter_edge_ai` (LiteRT-LM).** The model is downloaded in the app or picked as a file. `3524873`, `1957028`, Kalle.
- **AI-minne (offline)** (AI memory): Normalt 4 096 / Stort 8 192 tokens. Stort only on phones with 8 GB of RAM or more. `000c3fa`, Kalle.
- **Size bounds:** the on-device answer schema stays within 85 % of the 1 024-token output cap. A prompt budget counts 2.5 characters per token. Errors have precise codes such as GEMMA-LÄNGD. *Why:* the answer JSON was being cut off, which showed only as a vague error. `9809150`, Kalle.
- **Context compaction** at 100 / 70 / 45 %. The app learns from overflows and relaxes after 3 calm questions. `8b9482e`, `e59abe2`, Tage.

### The camera check

- **Visual comparison against library figures** (EmbeddingGemma, top-3 matches). The check never ticks a step. `7597c86`, Kalle.
- **Bedöm med AI** (Assess with AI): sends the photo plus the best library figures and the user's own photos. The answer is cited, and the button is disabled with a reason when no AI is available. `3e2db57`, `d4b4328`, Kalle.
- **The image model downloads in the foreground, one at a time.** *Why:* Samsung killed the background download at 2–3 %. `87d2f5f`, Kalle.
- **Figures are embedded right after the download**, and the work resumes if interrupted. `c8635a0`, `c2e4618`, a teammate. A model-loading bug was fixed in `b2dbee4` (Tage).

### Video and scan analysis (Skanna skyddsrummet)

**Tested (unit, widget and screenshot tests) and verified by Kalle on his phone on 2026-12-20.** Branch `Analays`, being merged to `main` on 2026-12-20. Decided by Kalle on 2026-12-20. User guide: [Scan the shelter](features/scan.md). **Skanna skyddsrummet** (Scan the shelter) is a new feature next to Kamerakoll, not a change to it.

- **No video to the local LLM.** Gemma's 4 096-token context leaves room for about 3–4 images per call, so a clip doesn't fit, and it would be very slow and drain the battery. Instead the video is broken into frames, and phase 1 uses **embeddings only** (EmbeddingGemma, the same matcher as Kamerakoll). Kalle chose "stage 3, match frames".
  - *Rejected:* sending the whole video; the Gemma assessment of frames for now (a later phase). Gemini's native video understanding online is also a later phase.
- **A guided live scan** with the camera open, using the `camera` package (BSD-3 licence) and its live frame stream. *Why:* `image_picker` can't stream frames. The video itself is never stored.
- **Speed: one frame at a time.** One embedding takes about 2 s on a flagship phone (the package's own figure), and more on a mid-range phone. So the camera hands over at most 2 frames a second, and the scan matches one frame at a time and drops the frames that arrive meanwhile. A cheap pure-Dart filter first drops frames that are dark (and suggests the torch), blurry, or near-duplicates of the last one.
  - *Rejected:* embedding 1–2 frames per second.
- **Accuracy first** (Kalle). A speed toggle comes in the next round.
- **The equipment list is the 22 items that have pictures in the library:** SK16 4:14, the MCF equipment pages and MCF0197. Each item links to its guide steps through the steps' source references; 6 items (the hatches, the sliding wall element, the overpressure valve, the air intake, the blast valve and the sign) have no step. *Why:* the 23 SR15 figures (construction, reinforcement and planning drawings) and a few general pictures are excluded, because they would give false matches. A test checks every figure section is either in the list or excluded.
  - The user's own hand-added photos also count as evidence when their name is an item's name, or their step covers exactly one item.
- **A see-through overlay at the bottom** (Kalle's request) shows the top 3 guesses, each with the library figure as a thumbnail and a percentage, both while filming and while a frame is being checked (**Jämför …**, Comparing). The percentage is the cosine score as `round(cos × 100)`, clamped to 0–100, labelled **Likhet 78 %** (Similarity). *Why:* it is not a calibrated probability, which keeps the grill-me rule against made-up percentages (round 6) until field data exists. The ranking uses a smoothed score over the last frames.
- **"Found"**: an item is found when it is the frame's own top item at ≥ 75 % (**Stark likhet**) once, or at ≥ 55 % (**Viss likhet**) in two frames. Only a frame's top item counts, so one frame never finds two look-alikes (the shelter door and the gas-tight door).
- **The coverage bar at the top is one line:** **Hittat N av 22** (Found N of 22), then the found items as ticked chips that scroll sideways. Items not yet seen are left out of the bar so it stays one line over the camera; the coaching hint names the next one or two to show (**Visa filtret och luftintaget**), those with a guide step first. The summary lists **Hittat** and **Inte sett**.
- **Torch:** a torch button in the app bar. A frame that is too dark gives **För mörkt. Tänd ficklampan.**; with the torch already on it says **För mörkt. Gå närmare eller rikta mot ljuset.** instead.
- **Auto-save** (Kalle): the 2 best frames per found item are saved to **Dokument → Mina dokument och bilder**, titled **Skanning:** (Scan:) followed by the item's Swedish name, and linked to the item's first guide step (none for the 6 items without a step). The summary says **N bilder sparade i Dokument.**
  - They are saved however the scan ends, once per scan, in the background: **Stoppa skanningen**, going back mid-scan, the app going to the background (which stops the scan), and a scan that fails (what was found before the failure).
  - No video is stored. Frames are re-encoded from pixels to PNG, so no EXIF, GPS or XMP stays, as for all photos.
  - They carry their own tag: a nullable `media_refs.source` column, `'scan'` for scan frames and NULL for hand-added photos, added in schema v3 by a migration that keeps existing rows (all of them NULL).
  - At most 2 scan photos per item over all scans: an older scan photo is replaced only by a better-scoring frame. Photos added by hand are never touched.
- **Scan frames stay out of Kamerakoll, Fråga's image search and the scan's own matching**, through that tag: the own-photo source skips tagged photos (Kalle: keep them out, and mark them with their own tag so it can't happen). A test checks that scan photos never reach Kamerakoll.
- **Kamerakoll is unchanged** (Kalle: "this video or guide thing is another feature"), except for one bug fix: each Kamerakoll photo was embedded twice, once for the library figures and once for the user's own photos. Now one embedding ranks both (`rankVector`). A regression test checks that a photo is embedded exactly once and that the figure and own-photo matches still show.
- **Entry points** (Kalle): a card **Skanna skyddsrummet**, "Filma rummet så hittar appen utrustningen", at the top of the **Guide** tab, above the notes and the phases; plus a **Skanna** (Scan) button in **Dokument → Mina dokument och bilder**, after **Ta foto** and **Välj från galleriet**. Neither is in Figma.
  - *Rejected:* Mer (hidden there); a fifth tab (not worth it for one feature); the Hem screen (it exists only on the unmerged `hemskarm` branch).
- **Support is checked before the camera permission.** A phone that can't run the image model sees **Skanningen stöds inte på den här enheten.** as soon as the page opens, with an explanation and only **Tillbaka** (Back), no **Försök igen**. *Why:* asking for the camera or offering a retry that can never succeed would waste the user's time.
- **No Figma frame exists** for the scan screen, so its design follows Kamerakoll. The scan never ticks a step and never uses approval words; a test checks every phase for that.
- **Open:** how accurate photos are against line drawings (not yet measured; the 75 % and 55 % thresholds are uncalibrated); the measured speed on a phone, flagship and mid-range; RAM and heat with the camera and the embedder running together. It needs the phone's on-device image model, so it does not run on the x86 emulator.

### Handover, privacy and security

- **QR handover:** an `SR48H1` prefix, compressed with zlib and base64url. It holds library steps only, warns when versions differ, and applies atomically. `3a2c598`, `3524873`, Kalle.
- **Photos are re-encoded from pixels**, which removes EXIF, GPS and XMP (longest side 2048 px). Documents are copied into app-private storage. `6b87a94`, Kalle.
- **Felsökningslogg** (Troubleshooting log): a rotating, sanitized log, with no questions, answers or keys, that can be copied, shared or cleared. *Why:* *"AI-tjänsten svarade inte"* gave no clue about what had failed. `9809150`, Kalle.
- **API keys** live in a git-ignored file that is passed in at build time. Keys in the PoC APK are an accepted risk (README §11), so the APK must not be shared. The log redacts anything that looks like a key.

### Platforms

- **A Windows desktop build for testing**, with a paged PDF viewer (`6687185`, `122ad97`), and **local AI on Windows** (`19b467c`). macOS and Linux are off. All Tage. *Why:* [I] faster testing without a phone.
  - The PDF reader's handle and page bar work with the paged viewer too (branch `Analays`, 2026-12-20). That path is covered by tests and the screenshot tests, but nobody has tried it by hand on Windows yet.

---

## 5. What changed from the original spec

| Original choice (2026-12-14) | Current choice | When | Why |
|---|---|---|---|
| Swedish only (in round 1 Kalle said "swedish and english", then narrowed the MVP to Swedish) | Swedish + English UI through `tr()`; AI answers and quotes stay Swedish | 2026-12-16, `93d3521` | Driven by Tage; English was in Kalle's first answer; [I] users who don't read Swedish |
| Fine-tuning on the official sources (Kalle's first idea, round 1) | Agentic RAG, no fine-tuning | Grill-me round 2, before `06958c2` | Gemini can't be fine-tuned through its API, and text fine-tuning doesn't teach photo recognition |
| Online AI = Gemini | Gemini + Groq, with an Online-tjänst setting | 2026-12-16, `6222b1f`, `18758bb` | Kalle asked for a free API; [I] Gemini was often overloaded |
| Citation rule: uncited → nothing | *Ur källorna* + *AI:ns egna tankar* | 2026-12-16, `328bd2f` | Answers were refused or silently cut |
| Guardrails only | Guardrails + opt-in Idéläge | 2026-12-16, `328bd2f` | [I] Practical stopgaps help in a crisis |
| Utrustning page | Dokument tab (official PDFs + own files) | 2026-12-15/16, `c2b8867`, `3e2db57` | Users need the original documents offline |
| Hybrid text search FTS5 + EmbeddingGemma 2 (accepted in grill-me round 2) | Keyword search only (FTS5/BM25) for text; EmbeddingGemma 2 only for matching figures | 2026-12-15 | Not recorded; [I] speed and model size on the phone |
| `flutter_gemma` | `flutter_edge_ai` (LiteRT-LM) | 2026-12-15, `3524873` | Not recorded |
| Android only | Android + Windows test build | 2026-12-16, `6687185` | Testing (Tage) |
| One Gemini model | Gemini fallback model with a cooldown | 2026-12-15, `956070e` | Frequent 503 errors |

---

## 6. Open questions and in-progress work

- **Quota auto-switch: merged to `main` on 2026-12-20** (`924f510`, `6041c22`); see "AI engines and switching" in section 4. Still unverified: the real 429 replies when a daily limit runs out.
- **Skanna skyddsrummet (branch `Analays`): verified by Kalle on his phone on 2026-12-20; being merged to `main` on 2026-12-20.** See "Video and scan analysis" in section 4. Open:
  - how accurate photo frames are against the library's line drawings (the Likhet score is uncalibrated);
  - the measured speed on a phone, flagship and mid-range;
  - RAM and heat with the camera and the embedder running together;
  - next rounds: a speed toggle, the Gemma assessment of frames, and Gemini's native video online.
- **Step picker and PDF reader (branch `Analays`): passed by the tester on 2026-12-20; being merged to `main` on 2026-12-20.** See "UI, Figma and design" in section 4. Open:
  - how dragging the handle feels on a long PDF on a real phone (only tested in widget and screenshot tests, where the pages are blank);
  - the Windows paged viewer with the handle and the page bar, not yet checked by hand;
  - Figma frames for both, not checked because the Figma MCP call limit was reached.
- **Stale lines in README and ISSUES: fixed on 2026-12-20.**
  - README §1 now names Groq and Gemini, the Dokument tab and the two languages; §3 says text search is keyword only; §7 and §8 list the real screens, modules and `flutter_edge_ai`; §11 names both keys.
  - ISSUES #1, #5, #6 and #12 have a "Later changed" note; the original text is kept.
  - `docs/README.md` now calls the tab Dokument.
- **GUI polish (branch `gui-polish`): passed by the tester and merged to `main` on 2026-12-20 (PR #5).** See "GUI polish" in section 4.
- **GUI polish round 2 (branch `page-and-chat-motion`): passed by the tester on 2026-12-21; not yet committed.** Page and tab transitions and chat motion are done; see "GUI polish, round 2" in section 4. Open:
  - the haptic strength and the smoothness of the motion, which only a phone can judge;
  - predictive back: add `android:enableOnBackInvokedCallback="true"` to the manifest after a phone check with the camera pages and the PDF reader;
  - the next rounds: skeleton loading, QR handover success feedback, the synchronous sqlite reads.
- **Fråga answers (branch `harness`): passed by the tester on 2026-12-23, committed as `9b6b71f`; not merged to `main`.** See "AI answers" in section 4. Open:
  - a test with real Gemma on a phone;
  - the known gaps in the safety filter and in the wording that triggers the gas notice.
- **Unmerged design work:** `new-gui-design` (design system, dark mode, Utseende), `wild-and-crazy` and the teammate branches built on it (`hemskarm`, `stepbystepguide`), plus `fraga-svar` and `update-agent-machine-notes`. Nobody has decided whether they will be merged.
- **Still open from the start:** the field test (issue 13), the ≥ 85 % / ≥ 75 % accuracy targets, and the pilot BRFs and *skyddsrumssakkunnig*.
