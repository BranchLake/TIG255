# Settings (Mer)

The **Mer** (More) tab holds your profile, the QR handover, the app's language and the AI settings. Use it to change the shelter details, switch between Swedish and English, choose how the AI works, or check that the AI model and the library are in place.

## Step by step

### 1. Open Mer
Tap **Mer** in the bottom bar. The list shows, from the top: **Skyddsrumsprofil** (Shelter profile), **Visa QR-kod** (Show QR code) with **Lämna över status** (Hand over status), **Skanna QR-kod** (Scan QR code) with **Ta emot status** (Receive status), **Språk** (Language), **AI-läge** (AI mode), **Online-tjänst** (Online service), **AI-minne (offline)** (AI memory (offline)), **Tankenivå** (Thinking level, shown as **Snabb** (Fast)), **Modellstatus** (Model status) and **Biblioteksversion** (Library version).

![The Mer tab: profile, QR rows, Språk set to Svenska, AI-läge set to Auto, Online-tjänst greyed out as Saknas, AI-minne set to Normalt (4 096), the model installed and library version 2026.12.1](../images/settings/5_1_mer.png)

The value on the right of each row is your current setting. For the QR rows, see [QR handover](qr-handover.md). In this picture the app has no key for any online service, so **Online-tjänst** is greyed out (see step 4).

### 2. Edit the profile
Tap **Skyddsrumsprofil**, change the fields, tap **Spara** (Save). You see **Profilen är sparad** (The profile is saved).

### 3. Choose the language
Tap **Språk** (Language) and pick **Svenska** or **English**. Each language is named in itself, so you can find your way back from either. The app changes language at once, on the screen you are on, and remembers the choice. Swedish is the default; the phone's own language setting is not used.

The app's own texts change: buttons, headings, messages, Flutter's own texts such as tooltips, and the guide's phases, steps, conditions and notes. AI answers and the quotes from the sources stay in Swedish. In English, numbers use a decimal point and no space before `%` (`2.6 GB`, `45%`).

![Choosing the language](../images/settings/5_1_mer_sprak.png)

![Mer in English](../images/settings/5_1_mer_english.png)

### 4. Choose the AI mode
Tap **AI-läge**. The **AI-läge** dialog opens with **Automatiskt** (Automatic), **Online-AI**, **AI på telefonen** (AI on the phone) and **Ingen AI** (No AI). Tap one; it applies at once. The row shows your choice, with **Automatiskt** shown as **Auto**. The same dialog opens when you tap the AI chip at the top of any screen. See [Choosing the AI mode](ai-mode.md).

![The Mer tab with AI-läge set to Ingen AI](../images/ai-mode/ai_lage_ingen_ai_mer.png)

### 5. Choose the online service
**Online-tjänst** (Online service) decides which online service answers when the app uses the online AI (in the **AI-läge** choices **Automatiskt** and **Online-AI**). Tap **Online-tjänst**. A dialog with the same title opens:
- **Automatiskt** (Automatic, the default): **Groq för textfrågor, Gemini för frågor med bild** (Groq for text questions, Gemini for questions with a photo). If Groq is busy, does not answer or is too slow, Gemini takes over.
- **Gemini**: **Gemini för alla frågor** (Gemini for all questions).
- **Groq**: **Groq för alla frågor. Kan inte läsa bilder.** (Groq for all questions. Cannot read photos.)

![The Online-tjänst dialog with Automatiskt selected, and Gemini and Groq with their descriptions](../images/settings/5_1_mer_online_ai.png)

The dot marks your current choice. Tap one: the dialog closes at once and the row shows your choice. The choice is saved on the phone.

A service this version of the app has no key for is greyed out, with **Saknar nyckel i den här versionen av appen.** (No key in this version of the app.) in place of its description. If the app has no key at all, the **Online-tjänst** row itself is greyed out with the value **Saknas** (Missing) and the same text under it, as in the picture in step 1.

### 6. Notice a saved service that has lost its key
A new version of the app may lack the key for the service you chose earlier, while it still has a key for another one. For example, you chose **Gemini**, and the new version only has a key for Groq. The app keeps your choice and does not change it by itself. Instead, the **Online-tjänst** row still shows your choice (here **Gemini**), with a red warning under it: **Gemini saknar nyckel i den här versionen av appen. Välj en annan tjänst.** (Gemini has no key in this version of the app. Choose another service.)

![The Mer tab: Online-tjänst shows Gemini, with the red warning that Gemini has no key and that you should choose another service](../images/settings/5_1_mer_online_tjanst_saknar_nyckel.png)

Until you fix it, the online AI cannot be used: in the **AI-läge** dialog, **Online-AI** is greyed out (see [Choosing the AI mode](ai-mode.md#4-read-why-a-choice-is-greyed-out)).

### 7. Pick another service
Tap **Online-tjänst**. In the dialog your saved choice still has the dot, but it is greyed out with **Saknar nyckel i den här versionen av appen.** under it. Tap a service that is not greyed out, for example **Automatiskt** or **Groq**.

![The Online-tjänst dialog: Gemini marked but greyed out with Saknar nyckel i den här versionen av appen., Automatiskt and Groq available](../images/settings/5_1_mer_online_tjanst_saknar_nyckel_dialog.png)

The dialog closes, the row shows your new choice and the red warning is gone at once. **Online-AI** in the **AI-läge** dialog can be picked again.

### 8. Set the AI memory (AI-minne (offline))
**AI-minne (offline)** sets how much text the AI on the phone (Gemma) can hold at once: your question, the source passages it reads and its answer, together. More memory lets it take in more of the sources for each question, but uses more of the phone's working memory (RAM). It only affects **AI på telefonen**, not the online AI.

Tap **AI-minne (offline)**. A dialog with the same title opens with two choices:
- **Normalt (4 096)** (Normal): the default. Works on every phone that can run the AI on the phone.
- **Stort (8 192)** (Large): twice as much text. Needs a phone with at least 8 GB RAM.

![The AI-minne (offline) dialog with Normalt (4 096) selected and Stort (8 192) available](../images/settings/ai_minne_01_dialog.png)

The dot marks your current choice.

### 9. Pick a size
Tap **Stort (8 192)** or **Normalt (4 096)**. The dialog closes at once and the row shows your choice. To close the dialog without changing anything, tap outside it.

![The Mer tab with AI-minne (offline) now set to Stort (8 192)](../images/settings/ai_minne_02_stort_valt.png)

The choice is saved on the phone and stays when you close the app. The AI on the phone uses the new size from your next question.

On a phone with less than 8 GB RAM, **Stort (8 192)** is greyed out with **Kräver en telefon med minst 8 GB RAM.** (Requires a phone with at least 8 GB RAM.) under it, and you cannot pick it.

**When the memory runs full.** The app fits each question into the AI memory before asking, but that fit is an estimate. The same applies to the AI detail steps on a guide step (**Visa detaljsteg (AI)**) and to the construction-year guess: long source sections are shortened to fit, and if the memory still runs full they are retried with less text. If the AI on the phone still reports that its memory is full, the app does not give up at once. It shortens what it sends and asks again, up to two times: older search results become short excerpts, earlier chat messages are shortened, and fewer and shorter source passages go into the answer. If the AI can't even search, the app searches the library for your question itself. Only when nothing fits do you see **Frågan och källorna fick inte plats i AI-minnet på telefonen. Ställ en kortare fråga, börja en ny chatt eller välj större AI-minne under Mer.** After the memory has run full once, the next questions start out shorter, and after a few questions without problems the app goes back to the normal length. Changing **AI-minne (offline)** starts over at the normal length.

![The dialog on a phone with less RAM: Stort (8 192) greyed out with the reason under it](../images/settings/ai_minne_03_stort_avstangt.png)

### 10. Read the status
**Modellstatus** shows **Installerad** (Installed), **Inte nedladdad** (Not downloaded), **Laddas ner** (Downloading), **Kontrollerar …** (Checking …) or **Stöds inte på den här enheten** (Not supported on this device). Under it, a card tells you more; when the model is ready it says **Modellen är installerad och klar** (The model is installed and ready). **Biblioteksversion** shows the version of the source library, for example **2026.12.1**.

## If something goes wrong
- **Kunde inte spara profilen. Försök igen.** (Could not save the profile. Try again.)
- **Appen kan inte spara på telefonen just nu. Det du anger sparas inte när appen stängs.** (The app cannot save on the phone right now. What you enter is not kept when the app closes.) A warning banner: restart the app. If it cannot start: **Appen kunde inte starta** (The app could not start).
- **Online-tjänst** shows **Saknas** and **Saknar nyckel i den här versionen av appen.**: this version of the app has no key for any online service. Use **AI på telefonen**; the guide works either way.
- **Online-tjänst** shows a red warning such as **Gemini saknar nyckel i den här versionen av appen. Välj en annan tjänst.**: the service you chose earlier has no key in this version, but another one has. Until you act, the online AI is not used. Tap **Online-tjänst** and pick a service that is not greyed out (see steps 5 and 6). The app never changes your choice by itself.
- **Stort (8 192)** is greyed out: the phone has less than 8 GB RAM. Keep **Normalt (4 096)**.

## Good to know
- **Tankenivå** is display only here; choose Snabb or Grundlig in **Fråga källorna**.
- Questions with a photo go to Gemini under **Automatiskt**, because Groq cannot read photos.
- If you chose **Stort (8 192)** and the app later finds the phone does not have enough RAM, it uses **Normalt (4 096)** instead.
- A phone sold as "8 GB" reports a little less to apps; the app allows for that, so such phones can pick **Stort (8 192)**.
