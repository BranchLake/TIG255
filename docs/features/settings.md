# Settings (Mer)

The **Mer** (More) tab holds your profile, the app's language and the AI settings.

## Step by step

### 1. Open Mer
The list shows **Skyddsrumsprofil**, **Visa QR-kod** / **Skanna QR-kod** (see [QR handover](qr-handover.md)), **Språk**, **AI-läge**, **Online-AI**, **AI-minne (offline)**, **Tankenivå** (Thinking level, shown as **Snabb**), **Modellstatus** and **Biblioteksversion**.

![The Mer tab](../images/settings/5_1_mer.png)

### 2. Edit the profile
Tap **Skyddsrumsprofil**, change the fields, tap **Spara** (Save). You see **Profilen är sparad** (The profile is saved).

### 3. Choose the language
Tap **Språk** (Language) and pick **Svenska** or **English**. Each language is named in itself, so you can find your way back from either. The app changes language at once, on the screen you are on, and remembers the choice. Swedish is the default; the phone's own language setting is not used.

The app's own texts change: buttons, headings, messages, Flutter's own texts such as tooltips, and the guide's phases, steps, conditions and notes. AI answers and the quotes from the sources stay in Swedish. In English, numbers use a decimal point and no space before `%` (`2.6 GB`, `45%`).

![Choosing the language](../images/settings/5_1_mer_sprak.png)

![Mer in English](../images/settings/5_1_mer_english.png)

### 4. Choose the AI mode
Tap **AI-läge**: **Automatiskt** (shown as **Auto**), **Endast online** (Online only) or **Endast på telefonen** (Only on the phone).

### 5. Choose the online AI
Tap **Online-AI** to pick which service answers when the phone is online:
- **Automatiskt** (the default): **Groq för textfrågor, Gemini för frågor med bild** (Groq for text questions, Gemini for questions with a photo). If Groq is busy or does not answer, Gemini takes over.
- **Gemini**: **Gemini för alla frågor** (Gemini for all questions).
- **Groq**: **Groq för alla frågor. Kan inte läsa bilder.** (Groq for all questions. Cannot read photos.)

A service the app has no key for is greyed out with **Saknar nyckel i den här versionen av appen.** (No key in this version of the app.) With no key at all the row shows **Saknas** (Missing).

![Choosing the online AI](../images/settings/5_1_mer_online_ai.png)

### 6. Read the status
**Modellstatus** shows **Installerad**, **Inte nedladdad**, **Laddas ner**, **Kontrollerar …** or **Stöds inte på den här enheten**. **Biblioteksversion** shows the library version.

## If something goes wrong
- **Kunde inte spara profilen. Försök igen.**
- **Appen kan inte spara på telefonen just nu. Det du anger sparas inte när appen stängs.** A warning banner: restart the app. If it cannot start: **Appen kunde inte starta**.

## Good to know
- **Tankenivå** is display only here; choose Snabb or Grundlig in **Fråga källorna**.
