# Guide (Guide)

The guide lists the phases and steps for preparing your shelter, each with its sources. You tick steps off as you do them.

## Step by step

### 1. Open a phase
Open the **Guide** tab. At the top is the card **Skanna skyddsrummet** (Scan the shelter); see [Scan the shelter](scan.md). Below it, phases are listed as **Fas 1: …** (Phase 1) with a count such as **1 av 5** (1 of 5) and a progress bar. Tap one.

![The Guide tab with the Skanna skyddsrummet card and five phases, nothing done yet](../images/guide/2_1_guide.png)

### 2. Read the steps
At the top of the phase you see how far you have come, for example **1 av 5 klara** (1 of 5 done), with a progress bar under it. Each step has a checkbox, a title, **Gör först: …** (Do first) if another step must come first, a condition in italics (for example "Gäller när luftslussen är monterbar."), and source chips such as **Källa: MCF0197 · s. 14** and **+1 källa** (+1 source).

![A phase with 1 av 5 klara and a progress bar at the top, and five steps, one ticked](../images/guide/2_2_guide_steg.png)

### 3. Tick a step
Tap the box next to a step you have done. The phone gives a short, light vibration and the box pops slightly larger for a moment. The title turns grey and is struck through, and the count and the progress bar move to the new value, for example from **1 av 5 klara** to **2 av 5 klara**. Ticks are saved on the phone.

![The same phase after ticking Ta fram inbyggda skyddsrumsdörrar: 2 av 5 klara, the bar further along, and the title struck through](../images/guide/2_2_guide_steg_bockat.png)

To undo, tap the box again. Unticking is quiet: no vibration and no message.

If saving fails you see **Bocken kunde inte sparas. Försök igen.** (The tick could not be saved. Try again.)

### 4. Finish a phase
Tick the last open step of a phase. This time the phone gives a firmer vibration, a check mark pops in next to the count (for example **3 av 3 klara**), and a message shows at the bottom of the screen for a few seconds: **Fasen är klar. Alla steg är bockade.** (Phase complete. All steps are ticked.)

![A finished phase: 3 av 3 klara with a check mark, a full progress bar, all steps struck through, and the message Fasen är klar. Alla steg är bockade.](../images/guide/2_2_guide_fasen_klar.png)

The message comes only at the moment the phase becomes complete. When you open a phase that is already complete, the check mark is simply there. If you untick one of its steps, the check mark shrinks away. Back in the **Guide** tab, a complete phase has the same check mark next to its count (see the English picture under "Good to know").

### 5. Open a step
Tap a step to see all its **Källor** (Sources). **Markera som klar** (Mark as done) ticks it from here, with the same vibration, and the same message if it was the phase's last step.

### 6. Read the source text
Tap a source chip. The **Källa** page shows **Citat ur källan, ordagrant** (Quote from the source, verbatim), and **Bilder och tabeller** (Pictures and tables) when the section has any. If a section has no text of its own you see **Avsnittet har ingen egen text. Se underavsnitten i källan.**

### 7. Show AI detail steps
On the step page tap **Visa detaljsteg (AI)** (Show detail steps (AI)). The AI reads the sources (**Läser källorna …**) and shows extra details under **Detaljsteg (AI)**. Each is marked **AI-genererad detalj** (AI-generated detail) and has its own source chip.

![A step with a Kamerakoll button and an AI detail](../images/guide/2_2b_stegdetalj_ai_detaljer.png)

The step page also has **Kamerakoll**; see [Camera check](camera-check.md).

## Reset the guide (Återställ guiden)

Use this when you want to start over, for example before a new drill or when the shelter has been returned to peacetime use. It removes every tick in the guide.

### 1. Find the reset button
Open the **Guide** tab and scroll to the bottom. Under the last phase there is a red button **Återställ guiden** (Reset the guide) with a circular arrow. It is greyed out and cannot be tapped while no step is done.

![The phase list with some steps done and the red Återställ guiden button at the bottom](../images/guide/2_1_guide_aterstall.png)

### 2. Tap Återställ guiden
A dialog opens: **Återställa guiden?** (Reset the guide?). It says how many steps are done, for example "4 steg är markerade som klara." (4 steps are marked as done; "1 steg är markerat som klart." for one step), followed by "Alla bockar i guiden tas bort. Skyddsrumsprofilen, foton och dokument finns kvar." (All ticks in the guide are removed. The shelter profile, photos and documents are kept.)

![The Återställa guiden? dialog with the buttons Avbryt and Återställ](../images/guide/2_1_guide_aterstall_dialog.png)

### 3. Confirm or cancel
- Tap **Återställ** (Reset) to remove all ticks. Every phase shows **0 av …**, the steps are unticked, and the message **Guiden är återställd.** (The guide has been reset.) appears at the bottom of the screen.
- Tap **Avbryt** (Cancel), tap outside the dialog, or press back to close it. Nothing changes.

The reset is saved on the phone, so it stays after you restart the app. Your shelter profile, your photos and your documents are kept.

## If something goes wrong
- **Guiden kunde inte återställas. Försök igen.** (The guide could not be reset. Try again.) Saving failed and no ticks were removed. Try again.
- **Biblioteket kunde inte öppnas.** The step library could not be opened. Restart the app; if that does not help, reinstall.
- **AI är inte tillgänglig just nu, så detaljsteg kan inte skapas. Steget ovan fungerar som vanligt.** No AI; the step still works.
- **Inga detaljsteg i källorna** (No detail steps in the sources). Nothing to add.
- **Försök igen** retries a failed detail request.

## Good to know
- AI details **ersätter inte steget** (do not replace the step) and are **inte räknade som klara** (never count as done or progress).
- Only you tick steps. Neither the AI nor Kamerakoll ever ticks one.
- **Fasen är klar** only means that every step in the phase is ticked. It never says that the shelter is ready or approved.
- If you have turned on the phone's setting to remove animations (on Android: **Ta bort animationer**, under accessibility), the boxes, counts and progress bars change at once, without moving. The vibrations stay; they follow the phone's own vibration setting.
- After a reset, a QR handover code made on this phone contains no done steps. See [QR handover](qr-handover.md).
- With **Mer → Språk → English** the phases, steps, conditions and notes are shown in English. The source texts and the AI details stay in Swedish.

![The guide's phases in English](../images/guide/2_1_guide_faser_english.png)

![A phase's steps in English](../images/guide/2_2_guide_steg_english.png)
