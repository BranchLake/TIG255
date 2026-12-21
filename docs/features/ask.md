# Ask the sources (Fråga källorna)

Ask a question about preparing your shelter. The answer comes from the handbooks in the app and shows where it says so.

## Before you start
- Online it uses the service chosen in **Mer** → **Online-tjänst** (Online service): Gemini or Groq (a key must be built into the app). Offline it uses the Gemma model on the phone (ARM64 phone, model downloaded). The chip at the top shows **Online-AI**, **AI på telefonen** or **Ingen AI**. Tap the chip to choose the AI mode; see [Choosing the AI mode](ai-mode.md).
- When no AI can answer, a banner at the top says why, and sending and **Försök igen** (Try again) are greyed out. See "If something goes wrong" below.

## Step by step

### 1. Pick the depth: Snabb
At the bottom of the **Fråga** (Ask) page there are two buttons, **Snabb** (Fast) and **Grundlig** (Thorough). Snabb is chosen from the start. Tap **Snabb**. A light blue banner with a lightning icon opens at the top of the page, under the conversation bar, and explains the mode.

![The Snabb banner at the top of the page](../images/ask/ask-level-snabb.png)

The banner says **Snabb: AI:n gör några få sökningar i källorna och svarar snabbt. Passar de flesta frågor.** (Fast: the AI makes a few searches in the sources and answers quickly. Suits most questions.) You can tap the button even when it is already chosen, just to read the explanation.

### 2. Or pick Grundlig
Tap **Grundlig** instead. The banner switches to a search icon and the text **Grundlig: AI:n söker i källorna upp till 10 gånger och tänker längre. Det kan ta flera minuter och drar mer batteri på telefonen.** (Thorough: the AI searches the sources up to 10 times and thinks longer. It can take several minutes and uses more battery on the phone.)

![The Grundlig banner, with Grundlig chosen at the bottom](../images/ask/ask-level-grundlig.png)

While a Grundlig answer is on its way, the app shows **Söker i källorna. Grundlig kan ta flera minuter.** (Searching the sources. Thorough can take several minutes.)

### 3. Close the explanation
Tap the **✕** at the right of the banner (its tooltip is **Stäng**, Close). The banner goes away; the mode you chose stays. To read it again, tap **Snabb** or **Grundlig** again.

### 4. Ask
Type in **Skriv din fråga** (Write your question) and tap **Skicka** (Send). You can attach a photo with **Lägg till foto** (**Ta foto** or **Välj från galleriet**).

### 5. Read the answer
The answer is marked **AI-genererat svar** (AI-generated answer). It starts with a short, direct answer to the question, followed by at most a couple of short paragraphs with details. It has **Ordagrant ur källorna** (Verbatim from the sources: quotes), **Förklaring i klarspråk:** (Explanation in plain language), source chips, the list **Källor** and the **Biblioteksversion**.

![An answer with quote, explanation and sources](../images/ask/ask-answer.png)

## If something goes wrong
- **Hittade inget i källorna** (Found nothing in the sources): the app does not guess. Rephrase, or look in the guide.
- **Det här kan appen inte hjälpa till med** (The app can't help with this): questions about changing the structure are refused; **Läs mer i källorna** points to the sources.
- Off-topic questions: "Fråga om att iordningställa ert skyddsrum, till exempel utrustning, ventilation eller vad som ska göras först."
- **Källorna säger olika** (The sources disagree): a short summary says how the sources differ, without choosing between them. Tap a source chip to read that section, or **Visa avsnitten** (Show the sections) to see both side by side.
- **AI är avstängd (Ingen AI). Guiden och källorna fungerar som vanligt.** (AI is turned off.) You picked **Ingen AI**. Tap the chip and pick **Automatiskt** to ask again.
- **Ingen internetanslutning. Online-AI kan inte användas just nu. Guiden fungerar ändå.** You picked **Online-AI** and there is no internet. Connect, or pick another mode.
- **Ingen AI är tillgänglig just nu. Guiden fungerar ändå.** Neither AI can answer right now. The guide works without AI.
- **Online-AI är inte tillgänglig just nu. Guiden fungerar som vanligt, också utan internet.** The app has no AI set up at all.
- **Svar från AI på telefonen (offline). Online-AI kunde inte nås.** With **Automatiskt**, the online AI failed, so the phone answered instead and the app tells you so.
- **Kunde inte läsa bilden.** The photo could not be read.

## Good to know
- The Snabb/Grundlig banner is not remembered. When you come back to the page it is closed, and opening or closing it never changes the mode you chose.
- If **Idéläge – nödlösningar och idéer** (Idea mode – stopgaps and ideas) is on, its pink banner **Idéläge är på: AI:n kan även föreslå nödlösningar och idéer utanför källorna. De visas märkta som idéer från AI:n.** (Idea mode is on: the AI may also suggest stopgaps and ideas beyond the sources. They are shown marked as ideas from the AI.) stays at the top too. The Snabb/Grundlig banner then sits above it. The Idéläge banner has no ✕; it goes away when you turn Idéläge off.

  ![The Grundlig banner above the Idéläge banner](../images/ask/ask-level-grundlig-ideas.png)
- An answer without sources becomes **Hittade inget i källorna**.
- The AI never says a shelter is safe or approved.
