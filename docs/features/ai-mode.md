# Choosing the AI mode (AI-läge)

The AI mode decides which AI answers your questions: the online AI, the AI on the phone, or no AI at all. By default the app chooses for you. Change it when you want to save data, keep everything on the phone, or turn the AI off.

## Step by step

### 1. Open the AI-läge dialog from the top bar
Every screen has a chip at the top right that shows which AI answers right now: **Online-AI** (Online AI, filled dot), **AI på telefonen** (AI on the phone, ring) or **Ingen AI** (No AI, grey dot). Tap the chip. The **AI-läge** (AI mode) dialog opens.

![The AI-läge dialog with all four choices available, Automatiskt marked](../images/ai-mode/ai_lage_valjare_alla.png)

The dialog lists, in this order:
- **Automatiskt** (Automatic): the default. The online AI when there is internet, the AI on the phone otherwise. If the online AI fails to answer, the app tries the phone once instead.
- **Online-AI**: only the online AI. Which online service answers (Gemini or Groq) is set in **Mer** → **Online-tjänst** (Online service), see [Choose the online service](settings.md#4-choose-the-online-service).
- **AI på telefonen**: only the AI model on the phone.
- **Ingen AI**: AI turned off. The guide and the sources still work.

The current choice is marked. While the app checks what can be used, the dialog shows **Kontrollerar …** (Checking …) for a moment.

### 2. Pick a mode
Tap a choice. It applies at once and the dialog closes. The chip shows the new state.

![The Guide after picking Ingen AI: the chip shows Ingen AI](../images/ai-mode/ai_lage_ingen_ai_guide.png)

Your choice is saved on the phone and is still there the next time you open the app.

### 3. Or change it from Mer
Open the **Mer** (More) tab and tap the **AI-läge** row. The same dialog opens. The row shows your current choice; **Automatiskt** is shown as **Auto**.

![The Mer tab with the AI-läge row showing Ingen AI](../images/ai-mode/ai_lage_ingen_ai_mer.png)

### 4. Read why a choice is greyed out
A choice that cannot be used right now is greyed out, with the reason under it. You cannot tap it. **Automatiskt** and **Ingen AI** can always be picked.

![The dialog with Online-AI and AI på telefonen greyed out, each with a reason](../images/ai-mode/ai_lage_valjare.png)

The reasons are:

| Choice | Reason shown | What it means |
|---|---|---|
| **Online-AI** | **Ingen internetanslutning** (No internet connection) | Connect to Wi-Fi or mobile data. |
| **Online-AI** | **Saknar nyckel i den här versionen av appen.** (No key in this version of the app.) | This build of the app has no key for any online service (neither Gemini nor Groq). Use the AI on the phone. |
| **Online-AI** | **Den valda online-tjänsten (Gemini) saknar nyckel. Byt under Mer, Online-tjänst.** (The chosen online service (Gemini) has no key. Change it under Mer, Online-tjänst.) | The service you chose in **Mer** → **Online-tjänst** has no key in this version, but another service has. The name in brackets is your saved service. Pick another service, see [Pick another service](settings.md#6-pick-another-service). |
| **AI på telefonen** | **Modellen är inte nedladdad** (The model is not downloaded) | Download the model, see [Getting the app ready](first-launch.md). |
| **AI på telefonen** | **Modellen laddas ner** (The model is downloading) | Wait until the download is done. |
| **AI på telefonen** | **Kontrollerar modellen …** (Checking the model …) | The app is test-loading the model. Try again shortly. |
| **AI på telefonen** | **Stöds inte på den här enheten** (Not supported on this device) | The phone cannot run the model (it needs an ARM64 phone). |

If the app cannot check at all, a choice shows **Inte tillgänglig just nu** (Not available right now).

When the saved online service has lost its key, **Online-AI** is greyed out with the name of that service:

![The AI-läge dialog over Mer: Online-AI greyed out with Den valda online-tjänsten (Gemini) saknar nyckel. Byt under Mer, Online-tjänst.](../images/ai-mode/ai_lage_valjare_online_tjanst_saknar_nyckel.png)

### 5. Use the app with Ingen AI
With **Ingen AI**, the guide, the steps, the ticks and the sources work as usual. In **Fråga källorna** (Ask the sources) a grey info banner says **AI är avstängd (Ingen AI). Guiden och källorna fungerar som vanligt.** (AI is turned off (No AI). The guide and the sources work as usual.) The send button is greyed out.

![Fråga källorna with Ingen AI: the info banner and a greyed-out send button](../images/ai-mode/ai_lage_ingen_ai_fraga.png)

If an earlier question failed, its **Försök igen** (Try again) button is greyed out too while the AI is off.

![An earlier error, AI-tjänsten svarade inte i tid. Försök igen., with Försök igen greyed out under the Ingen AI banner](../images/ai-mode/ai_lage_fraga_fel_ingen_ai.png)

**Visa detaljsteg (AI)** (Show detail steps (AI)) on a guide step shows the same banner text instead of detail steps. To use the AI again, tap the chip and pick **Automatiskt**.

## If something goes wrong
- The chip shows **Ingen AI** though you picked **Online-AI** or **AI på telefonen**: the mode you picked cannot be used right now (for example no internet, or the model is missing). The app keeps your choice and does not switch on its own. Pick **Automatiskt**, or fix the cause.
- **Ingen internetanslutning. Online-AI kan inte användas just nu. Guiden fungerar ändå.** (No internet connection. Online AI cannot be used right now. The guide still works.) Shown in **Fråga källorna** when you picked **Online-AI** and there is no internet. Connect, or pick **Automatiskt** or **AI på telefonen**.
- **Online-AI** is greyed out with **Den valda online-tjänsten (Gemini) saknar nyckel. Byt under Mer, Online-tjänst.**: the online service you chose earlier has no key in this version of the app. With **Automatiskt** the app uses the AI on the phone meanwhile. Open **Mer** → **Online-tjänst** and pick a service that is not greyed out; the warning goes away at once. See [Settings](settings.md#5-notice-a-saved-service-that-has-lost-its-key).
- **Ingen AI är tillgänglig just nu. Guiden fungerar ändå.** (No AI is available right now. The guide still works.) Shown with **Automatiskt** when neither AI can answer. The guide works fully without AI.

## Good to know
- On a narrow screen, or with large system text, the chip shrinks to a round dot with the same colours. It works the same: tap it to open **AI-läge**.

  ![Fråga källorna at large text size with Ingen AI: the chip is a small round button at the top right](../images/ai-mode/ai_lage_kompakt_chip_fraga.png)

- Screen readers read the chip as a button, "AI-läge: " followed by the state, for example "AI-läge: Ingen AI", with the hint "byta AI-läge" (change AI mode).
- With **Automatiskt** and no internet, only the AI on the phone is used.
- With **Online-AI** or **AI på telefonen** the app never falls back to the other AI.
- Each answer says which AI wrote it: **Svar från online-AI** (Answer from online AI) or **Svar från AI på telefonen (offline)** (Answer from the AI on the phone (offline)).
- Whatever the mode, the AI never says a shelter is safe or approved, and an answer without sources becomes **Hittade inget i källorna** (Found nothing in the sources).
