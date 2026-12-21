# Camera check (Kamerakoll)

Kamerakoll compares a photo of your shelter with figures in the library and shows the three that look most like it. It helps you see which source figure to read. It is a visual comparison, not an approval.

## Before you start
- An ARM64 phone. Otherwise you see **Stöds inte på den här enheten** (Not supported on this device).
- An image model of about 388 MB, downloaded once. Afterwards the comparison works offline.

## Step by step

### 1. Open Kamerakoll
Open a step in the **Guide** and tap **Kamerakoll**.

### 2. Download the image model (first time only)
You see: "Kamerakoll behöver en bildmodell på telefonen. Den är 388 MB och laddas ner en gång." Tap **Ladda ner** (Download). Progress shows **Laddar ner modellen … 45 %**.

### 3. Wait while the library pictures are prepared (first time only)
Right after the download the app runs every picture from the library PDFs through the image model once and saves the result on the phone. You see **Förbereder bibliotekets bilder … 45 %** (Preparing the library's pictures) and "Appen går igenom bibliotekets bilder en gång. Sedan går jämförelsen snabbt och utan nätverk." The photo buttons appear when it is done.

You can leave the page. The work goes on while the app is open, and if the app is closed it continues from where it stopped the next time the app starts.

![Preparing the library pictures](../images/camera-check/2_3_kamerakoll_forbereder.png)

### 4. Take or choose a photo
Tap **Ta foto** (Take photo) or **Välj bild** (Choose picture).

### 5. Read the matches
Under **Liknar** (Looks like) you see your photo (**Ditt foto**) next to a library figure, for example **Liknar Figur 5:22a: Stark likhet** (Looks like Figure 5:22a: Strong similarity), with a caption and a source chip. The levels are **Stark likhet**, **Viss likhet** (Some similarity) and **Svag likhet** (Weak similarity).

![Top matches with similarity levels](../images/camera-check/2_3_kamerakoll_traffar.png)

### 6. Let the AI look at the photo (optional)
Tap **Bedöm med AI** (Assess with AI). The AI reads the step's own sections in the library and the sections of the matching figures. It then goes through what those sections say should hold and what a photo can show, one point at a time.

Under **Vad fotot visar** (What the photo shows) each point gets its own row:
- The requirement, for example **Dörröppningarna ska vara fria** (The doorways must be clear), with its source chip.
- A status: **Ser ut så** (Looks so), **Ser inte ut så** (Does not look so) or **Syns inte på fotot** (Not visible in the photo).
- One sentence about what the photo actually shows, for example "Dörröppningen är tom, inga föremål står i vägen." (The doorway is empty, nothing is in the way.)

Above the rows it says **AI:ns bedömning av fotot, inte en besiktning. Kontrollera själv på plats.** (The AI's assessment of the photo, not an inspection. Check on site yourself.) The quotes from the sources follow below. A row is only shown when its requirement cites a library passage that the AI really read.

![The AI's assessment, point by point](../images/camera-check/2_3_kamerakoll_bedomning_punkter.png)

## If something goes wrong
- **Nedladdningen misslyckades. Försök igen.** Download failed; tap **Ladda ner** again.
- **Bibliotekets bilder kunde inte förberedas. Försök igen.** The library pictures could not be prepared. Tap **Försök igen** (Try again); pictures already done are kept.
- **Jämförelsen misslyckades. Försök med ett annat foto.** Try another photo.

## Good to know
- The page says: **Det här är en visuell jämförelse med bibliotekets bilder, inte ett godkännande. Kamerakoll bockar aldrig av något steg. Det gör du själv.**
- A strong match never means your shelter is safe or approved.
- **Ser ut så** only describes the photo. The AI never says that the shelter is approved, safe or meets the requirements.
