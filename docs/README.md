# Shelter (Skyddsrum 48h): user guides

One guide per feature. UI texts are quoted exactly as they appear in the app (Swedish), with an English translation the first time.

- [Getting the app ready](features/first-launch.md): the three set-up steps (AI model, profile, construction year, including "Gissa byggåret").
- [Guide](features/guide.md): phases, steps, sources, ticking steps (with a short vibration, and **Fasen är klar** when a phase is finished), the AI detail steps and resetting all ticks.
- [Camera check](features/camera-check.md): compare a photo with the library's figures from a step.
- [Scan the shelter](features/scan.md): film the shelter, see which of 22 equipment items look like the library's pictures (**Likhet**, a similarity, not a verdict), and get the best pictures saved in Dokument.
- [Ask the sources](features/ask.md): ask a question and get a cited answer; a red warning for questions about gas, and no yes or no on whether your shelter is safe; tap Snabb or Grundlig to see what each answer mode means; pulsing dots and a busy send button while the app searches, and the chat glides down only when you are not reading further up.
- [Documents (Dokument)](features/documents.md): the Dokument tab, with the official sources (Officiella källor) and your own photos and documents (Mina dokument och bilder), kept on the phone; link a photo to a guide step with Koppla till steg.
- [Reading a PDF](features/pdf-reader.md): read the official PDFs offline, drag the fast-scroll handle on the right edge, or tap Sida N av M to go straight to a page.
- [QR handover](features/qr-handover.md): move your ticked steps to another phone.
- [Choosing the AI mode](features/ai-mode.md): tap the AI chip or Mer → AI-läge to pick Automatiskt, Online-AI, AI på telefonen or Ingen AI.
- [Settings (More)](features/settings.md): profile, QR rows, AI mode, Online-tjänst (Gemini or Groq, with a warning when the chosen one has no key), AI-minne (offline) (how much text the phone's AI holds at once), model status and library version.

Background (not a feature guide):
- [Design decisions](design-decisions.md): why the app works the way it does, from the grill-me session at the start to today (including the GUI polish: motion, haptics and button spacing, and round 2: page and tab transitions and chat motion), with what was rejected and what changed.

Moving around the app:
- The four tabs at the bottom (**Guide**, **Fråga** (Ask), **Dokument** (Documents), **Mer** (More)) keep where you were: typed text, scroll position and an open PDF are still there when you come back. A new tab fades in, with a short vibration; tapping the tab you are already on does nothing. A new page fades and slides in, and back fades it out. With the phone's *Ta bort animationer* (Remove animations) setting, all of this is instant.

Limits that apply across the app:
- The on-device AI (Gemma), Kamerakoll and Skanna skyddsrummet need an ARM64 phone. On other devices (such as the x86 emulator) they show **Stöds inte på den här enheten** (Not supported on this device); the scan says **Skanningen stöds inte på den här enheten.**
- The online AI needs a Gemini or Groq key built into the app. Without it the app says online AI is unavailable and the guide still works.
- QR scanning needs a real camera.
- The app does not judge whether a shelter is safe or approved. Its check reacts to words and can miss unusual phrasings; ask a certified shelter expert.
