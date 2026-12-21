# Ask the sources (Fråga källorna)

Ask a question about preparing your shelter. The answer comes from the handbooks in the app and shows where it says so.

## Before you start
- Online it uses the service chosen in **Mer** → **Online-tjänst** (Online service): Gemini or Groq (a key must be built into the app). Offline it uses the Gemma model on the phone (ARM64 phone, model downloaded). The chip at the top shows **Online-AI**, **AI på telefonen** or **Ingen AI**. Tap the chip to choose the AI mode; see [Choosing the AI mode](ai-mode.md).
- When no AI can answer, a banner at the top says why, and sending and **Försök igen** (Try again) are greyed out. See "If something goes wrong" below.

## Step by step

### 1. Pick the depth
At the bottom choose **Snabb** (Quick) or **Grundlig** (Thorough). Grundlig can take several minutes: **Söker i källorna. Grundlig kan ta flera minuter.**

### 2. Ask
Type in **Skriv din fråga** (Write your question) and tap **Skicka** (Send). You can attach a photo with **Lägg till foto** (**Ta foto** or **Välj från galleriet**).

### 3. Read the answer
The answer is marked **AI-genererat svar** (AI-generated answer). It starts with a short, direct answer in plain language. When you ask how to do something, numbered steps follow under **Gör så här** (Do this).

![An answer with steps](../images/ask/ask-steps.png)

Tap **Källor: …** (Sources) to check the answer. It opens the quotes under **Ordagrant ur källorna** (Verbatim from the sources) and a chip for every source. Tap a chip to read the section. The **Biblioteksversion** is at the bottom.

![The same answer with the sources open](../images/ask/ask-steps-sources.png)

### 4. Answer if the app asks back
Sometimes the help depends on which type you have. The app then asks first, for example when you write "Hur byter jag filtret på ventilen?" Write what you see, or tap **Lägg till foto** (Add photo) and send the picture; you don't have to write anything with it. If you can't tell, write "vet inte" (don't know) and the app helps as far as it can.

![The app asks which filter you have](../images/ask/ask-follow-up.png)

## If something goes wrong
- **Hittade inget i källorna** (Found nothing in the sources): the app does not guess. Rephrase, or look in the guide.
- **Det här kan appen inte hjälpa till med** (The app can't help with this): questions about changing the structure are refused; **Läs mer i källorna** points to the sources.
- Off-topic questions: "Fråga om att iordningställa ert skyddsrum, till exempel utrustning, ventilation eller vad som ska göras först."
- **Källorna säger olika** (The sources disagree): the app says what differs but does not choose. Read both under **Källor**.
- **AI är avstängd (Ingen AI). Guiden och källorna fungerar som vanligt.** (AI is turned off.) You picked **Ingen AI**. Tap the chip and pick **Automatiskt** to ask again.
- **Ingen internetanslutning. Online-AI kan inte användas just nu. Guiden fungerar ändå.** You picked **Online-AI** and there is no internet. Connect, or pick another mode.
- **Ingen AI är tillgänglig just nu. Guiden fungerar ändå.** Neither AI can answer right now. The guide works without AI.
- **Online-AI är inte tillgänglig just nu. Guiden fungerar som vanligt, också utan internet.** The app has no AI set up at all.
- **Svar från AI på telefonen (offline). Online-AI kunde inte nås.** With **Automatiskt**, the online AI failed, so the phone answered instead and the app tells you so.
- **Kunde inte läsa bilden.** The photo could not be read.

## Good to know
- The sources often say *that* something must be done, not *how*. Then you see **Källorna beskriver inte varje steg. …** (The sources do not describe every step) instead of steps the AI made up.
- Steps for filters, valves and doors come with **AI:n kan ha missförstått källan. …** (The AI may have misread the source). Compare with the instructions on the equipment.
- Groq can't read photos. Use Gemini or the AI on the phone to ask with a picture.
- An answer without sources becomes **Hittade inget i källorna**.
- The AI never says a shelter is safe or approved.
