# Settings (Mer)

The **Mer** (More) tab holds your profile, the QR handover and the AI settings. Use it to change the shelter details, choose how the AI works, or check that the AI model and the library are in place.

## Step by step

### 1. Open Mer
Tap **Mer** in the bottom bar. The list shows, from the top: **Skyddsrumsprofil** (Shelter profile), **Visa QR-kod** (Show QR code) with **Lämna över status** (Hand over status), **Skanna QR-kod** (Scan QR code) with **Ta emot status** (Receive status), **AI-läge** (AI mode), **Online-AI** (Online AI), **AI-minne (offline)** (AI memory (offline)), **Tankenivå** (Thinking level, shown as **Snabb** (Fast)), **Modellstatus** (Model status) and **Biblioteksversion** (Library version).

![The Mer tab: profile, QR rows, AI-läge set to Auto, Online-AI greyed out as Saknas, AI-minne set to Normalt (4 096), the model installed and library version 2026.12.1](../images/settings/5_1_mer.png)

The value on the right of each row is your current setting. For the QR rows, see [QR handover](qr-handover.md). In this picture the app has no key for any online AI, so **Online-AI** is greyed out (see step 4).

### 2. Edit the profile
Tap **Skyddsrumsprofil**, change the fields, tap **Spara** (Save). You see **Profilen är sparad** (The profile is saved).

### 3. Choose the AI mode
Tap **AI-läge**. The **AI-läge** dialog opens with **Automatiskt** (Automatic), **Online-AI**, **AI på telefonen** (AI on the phone) and **Ingen AI** (No AI). Tap one; it applies at once. The row shows your choice, with **Automatiskt** shown as **Auto**. The same dialog opens when you tap the AI chip at the top of any screen. See [Choosing the AI mode](ai-mode.md).

![The Mer tab with AI-läge set to Ingen AI](../images/ai-mode/ai-mode_03_mer.png)

### 4. Choose the online AI
**Online-AI** decides which online service answers when the app uses the online AI (in the **AI-läge** choices **Automatiskt** and **Online-AI**). Tap **Online-AI**. A dialog with the same title opens:
- **Automatiskt** (Automatic, the default): **Groq för textfrågor, Gemini för frågor med bild** (Groq for text questions, Gemini for questions with a photo). If Groq is busy, does not answer or is too slow, Gemini takes over.
- **Gemini**: **Gemini för alla frågor** (Gemini for all questions).
- **Groq**: **Groq för alla frågor. Kan inte läsa bilder.** (Groq for all questions. Cannot read photos.)

![The Online-AI dialog with Automatiskt selected, and Gemini and Groq with their descriptions](../images/settings/5_1_mer_online_ai.png)

The dot marks your current choice. Tap one: the dialog closes at once and the row shows your choice. The choice is saved on the phone.

A service this version of the app has no key for is greyed out, with **Saknar nyckel i den här versionen av appen.** (No key in this version of the app.) in place of its description. If the app has no key at all, the **Online-AI** row itself is greyed out with the value **Saknas** (Missing) and the same text under it, as in the picture in step 1.

### 5. Set the AI memory (AI-minne (offline))
**AI-minne (offline)** sets how much text the AI on the phone (Gemma) can hold at once: your question, the source passages it reads and its answer, together. More memory lets it take in more of the sources for each question, but uses more of the phone's working memory (RAM). It only affects **AI på telefonen**, not **Online-AI**.

Tap **AI-minne (offline)**. A dialog with the same title opens with two choices:
- **Normalt (4 096)** (Normal): the default. Works on every phone that can run the AI on the phone.
- **Stort (8 192)** (Large): twice as much text. Needs a phone with at least 8 GB RAM.

![The AI-minne (offline) dialog with Normalt (4 096) selected and Stort (8 192) available](../images/settings/ai_minne_01_dialog.png)

The dot marks your current choice.

### 6. Pick a size
Tap **Stort (8 192)** or **Normalt (4 096)**. The dialog closes at once and the row shows your choice. To close the dialog without changing anything, tap outside it.

![The Mer tab with AI-minne (offline) now set to Stort (8 192)](../images/settings/ai_minne_02_stort_valt.png)

The choice is saved on the phone and stays when you close the app. The AI on the phone uses the new size from your next question.

On a phone with less than 8 GB RAM, **Stort (8 192)** is greyed out with **Kräver en telefon med minst 8 GB RAM.** (Requires a phone with at least 8 GB RAM.) under it, and you cannot pick it.

![The dialog on a phone with less RAM: Stort (8 192) greyed out with the reason under it](../images/settings/ai_minne_03_stort_avstangt.png)

### 7. Read the status
**Modellstatus** shows **Installerad** (Installed), **Inte nedladdad** (Not downloaded), **Laddas ner** (Downloading), **Kontrollerar …** (Checking …) or **Stöds inte på den här enheten** (Not supported on this device). Under it, a card tells you more; when the model is ready it says **Modellen är installerad och klar** (The model is installed and ready). **Biblioteksversion** shows the version of the source library, for example **2026.12.1**.

## If something goes wrong
- **Kunde inte spara profilen. Försök igen.** (Could not save the profile. Try again.)
- **Appen kan inte spara på telefonen just nu. Det du anger sparas inte när appen stängs.** (The app cannot save on the phone right now. What you enter is not kept when the app closes.) A warning banner: restart the app. If it cannot start: **Appen kunde inte starta** (The app could not start).
- **Online-AI** shows **Saknas** and **Saknar nyckel i den här versionen av appen.**: this version of the app has no online AI. Use **AI på telefonen**; the guide works either way.
- **Stort (8 192)** is greyed out: the phone has less than 8 GB RAM. Keep **Normalt (4 096)**.

## Good to know
- **Tankenivå** is display only here; choose Snabb or Grundlig in **Fråga källorna**.
- Questions with a photo go to Gemini under **Automatiskt**, because Groq cannot read photos.
- If you chose **Stort (8 192)** and the app later finds the phone does not have enough RAM, it uses **Normalt (4 096)** instead.
- A phone sold as "8 GB" reports a little less to apps; the app allows for that, so such phones can pick **Stort (8 192)**.
