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
Type in **Skriv din fråga** (Write your question) and tap **Skicka** (Send, the round button with the arrow). You can attach a photo with **Lägg till foto** (Add photo: **Ta foto** or **Välj från galleriet**); the chosen photos show in a row above the text field, which slides open.

The phone gives a short, light vibration when the question is sent. With an empty text field, tapping **Skicka** does nothing and does not vibrate.

### 5. Wait while the app searches
Your question appears in a blue bubble on the right, fading in and sliding up a little. Under it, three small dots pulse in turn next to **Söker i källorna …** (Searching the sources …). With Grundlig the text is **Söker i källorna. Grundlig kan ta flera minuter.**

![The question, the pulsing dots with "Söker i källorna …", and the greyed-out send button with a progress ring](../images/ask/chat-thinking.png)

While the answer is on its way:
- the **Skicka** button is greyed out and shows a small spinning ring instead of the arrow, so you can't send the same question twice. You can type your next question, but you can send it only when the answer has come;
- the **Ny konversation** (New conversation) button at the top right is greyed out too;
- there is no way to cancel a question that is on its way.

### 6. Read the answer
The answer fades in where the dots were, and the **Skicka** button turns blue again with its arrow. The answer is marked **AI-genererat svar** (AI-generated answer). It starts with a short, direct answer to the question, followed by at most a couple of short paragraphs with details. The details give the measures, parts and steps your question is about, when the sources have them. With the AI on the phone the sourced part is at most two paragraphs, what to do first. It has **Ordagrant ur källorna** (Verbatim from the sources: quotes), **Förklaring i klarspråk:** (Explanation in plain language), source chips, the list **Källor** and the **Biblioteksversion**. The bar at the top now shows the question as the conversation's name.

![An answer with quote, explanation and sources](../images/ask/chat-answer.png)

**A text that ends with " …"** was too long for the AI on the phone, and something is missing. The app ends it at the last whole sentence. It ends at a word instead if there is no whole sentence, or if the missing part reads like a warning or an exception. Open the source chip to read the full text. An own thought or idea that was cut off this way is not shown at all.

If an error comes instead of an answer, it fades in the same way.

### 7. Questions about gas: read the red warning first
If your question is about a gas leak, a smell of gas or gas from outside (for example **Det luktar gas i skyddsrummet, vad gör vi?**, It smells of gas in the shelter, what do we do?), a red box with a warning triangle appears under your question as soon as you send it. You don't have to wait for the answer. The box stays there while the app searches, whatever the answer says, and also if the question fails:

**Läcker en gasledning, gasflaska eller gasspis? Då är det en nödsituation. Undvik eld och gnistor, gå ut och ring 112. Kommer gasen utifrån, till exempel vid ett larm, ska du inte gå ut: följ myndigheternas anvisningar.** (Is a gas pipe, gas bottle or gas cooker leaking? Then it is an emergency. Avoid flames and sparks, get out and call 112. If the gas comes from outside, for example during an alarm, do not go out: follow the authorities' instructions.)

![The red gas warning under the question, while the app is still searching](../images/ask/ask-gas-leak-waiting.png)

![The same warning above the finished answer](../images/ask/ask-gas-leak.png)

This is a fixed text in the app, not written by the AI. The app decides to show it from the words in your question, so an unusual way of asking can be missed. If no AI is available you can't send a question, so there is no warning either. **In an emergency, do not wait for the app: call 112.**

## Asking whether your shelter is safe
The app cannot judge your shelter. If you ask straight out, for example **Är vårt skyddsrum säkert?** (Is our shelter safe?), a bare **Ja.** (Yes) or **Nej.** (No) at the start of a text is removed. The rest of the answer and its sources stay, and this notice is shown: **Appen kan inte avgöra om ett skyddsrum är godkänt eller säkert. Vänd dig till en certifierad skyddsrumssakkunnig för en bedömning.** (The app can't judge whether a shelter is approved or safe. Ask a certified shelter expert for an assessment.) If nothing with a source is left, the card says **Hittade inget i källorna**, still with the notice.

This applies to short, direct questions about the shelter or the people in it. A question about a supply, a part or a condition (**Räcker vårt vatten i tre dygn?**, Is our water enough for three days?) is an ordinary question and can be answered with yes or no.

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
- **Scrolling.** When the answer comes, the conversation glides down to show it, but only if you were at (or near) the bottom, or had just sent the question. If you have scrolled up to read an earlier answer, the app leaves you where you are. A saved conversation you open from **Historik** (History) opens at its end at once, and its old questions and answers don't fade in again.
- **Banners slide.** The Snabb/Grundlig banner, the Idéläge banner, the "no AI available" banner and the photo row slide open and closed instead of appearing at once.
- **Fewer animations.** If the phone's **Ta bort animationer** (Remove animations) setting is on, all of this happens at once: no gliding, no fading, the dots stand still and the send button shows an hourglass instead of the spinning ring. The vibration on send stays; it follows the phone's own vibration setting.
- **Screen readers** read a new question and answer once it has faded in (about a quarter of a second).
- The Snabb/Grundlig banner is not remembered. When you come back to the page it is closed, and opening or closing it never changes the mode you chose.
- If **Idéläge – nödlösningar och idéer** (Idea mode – stopgaps and ideas) is on, its pink banner **Idéläge är på: AI:n kan även föreslå nödlösningar och idéer utanför källorna. De visas märkta som idéer från AI:n.** (Idea mode is on: the AI may also suggest stopgaps and ideas beyond the sources. They are shown marked as ideas from the AI.) stays at the top too. The Snabb/Grundlig banner then sits above it. The Idéläge banner has no ✕; it goes away when you turn Idéläge off.

  ![The Grundlig banner above the Idéläge banner](../images/ask/ask-level-grundlig-ideas.png)
- An answer without sources becomes **Hittade inget i källorna**.
- **The AI does not get to judge your shelter, but the check is not perfect.** The app removes sentences with words such as *godkänd* (approved) or *säker* (safe) and shows the notice above. It reacts to words, so an unusually worded claim (for example **Alla i huset är då skyddade.**, Everyone in the house is then protected) can get through, and a correct requirement (for example **Kärlen ska vara godkända för förvaring av livsmedel.**, The containers must be approved for storing food) can be removed. Only a certified shelter expert can judge a shelter.
