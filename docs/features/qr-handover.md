# QR handover (Överlämning med QR)

Move your progress to another phone with a QR code, for example when a new person takes over the shelter.

## Before you start
- Two phones with the app. The receiving phone needs a working camera and camera permission.

## Step by step

### 1. Show the code (old phone)
Open **Mer**, tap **Visa QR-kod** (Show QR code, "Lämna över status"). The page shows the code, **Biblioteksversion**, **Skapad** (Created) and **Klara steg** (Done steps). Raise the screen brightness if it is hard to scan.

![The QR code](../images/qr-handover/handover_show.png)

### 2. Scan (new phone)
Open **Mer**, tap **Skanna QR-kod** (Scan QR code, "Ta emot status") and aim the camera at the code.

### 3. Check the preview
**Koden innehåller** (The code contains) shows **Klara steg**, **Senast klart**, **Biblioteksversion** and **Utgåva** (Edition). Warnings appear if the library versions differ.

![Preview with a warning](../images/qr-handover/handover_preview_warning.png)

### 4. Replace
Tap **Ersätt min status** (Replace my status) or **Avbryt**. Then you see **Status ersatt** (Status replaced): "Den här telefonen har nu samma status som den andra." Tap **Klar**.

## If something goes wrong
- **Koden kunde inte användas** (The code could not be used): tap **Skanna igen**. Also **Koden kunde inte läsas.**
- **Kameran är avstängd** (The camera is off): allow the camera in the phone's settings, then **Försök igen**. Also **Kameran kunde inte startas.**
- **Det gick inte att skapa koden. Försök igen.**
- **Det gick inte att spara. Din gamla status är kvar.**

## Good to know
- Your current status is replaced. Steps you ticked but that are not in the code become not done.
- Only ticked library steps are included. **Anteckningar, foton och egna steg lämnas inte över.**
- Steps that do not exist on the receiving phone are skipped (the preview says how many).
- If you reset the guide (**Återställ guiden**, see [Guide](guide.md#reset-the-guide-återställ-guiden)), the page shows **Klara steg: 0** and the code hands over no done steps.
