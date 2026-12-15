# Granskning av steglistan för SR15

Granskad av: ____________________  datum: ____________

- Steglista: `assets/guide/steps_sr15.json`
- Steglistans version: 2
- Biblioteksversion: 2026.12.0 (bibliotekets manifest: 2026.12.0)
- Antal faser: 5, steg: 18, noteringar: 4
- Kontrollsumma för steglistan: d12db505

Genererad av `tool/guide/make_review.py`. Redigera inte för hand: ändra steglistan och kör
`python3 -I tool/guide/make_review.py` igen.

## Så granskar du

Steglistan bygger på MCF0197, *Till dig som äger och ska underhålla ett skyddsrum*,
avsnittet "Så här ställs skyddsrummet i ordning" (s. 14–15). Varje stegs första källa
(primär källa) är en punkt i den listan. Steg som delar upp punkten "Montera utrustning
…" har dessutom en mer specifik källa i SR 15 eller SK 16.

Kontrollera för varje steg att

1. de citerade texterna stöder steget, och att steget inte lägger till krav som inte står där,
2. stegtexten inte säger att något är godkänt, säkert eller uppfyller kraven,
3. steget inte är en instruktion om byggnadsändring,
4. "Gör först" bara finns där källan anger en ordning eller det är fysiskt nödvändigt
   (det är bara en hänvisning; steg låses aldrig),
5. villkoret ("Gäller när …") stämmer med källan.

Kryssa i rutan när steget är granskat. Skriv kommentarer direkt under steget.

Sidnummer är PDF-sidor, med tryckt sida inom parentes när den skiljer sig.
För de långa kontrollavsnitten i SK 16 (4:14:xx) visas bara de kontrollpunkter som
stöder steget; hela avsnittet finns i PDF:en.

## Noteringar för hela guiden

#### Notering `sr15.not.ritning`: Följ skyddsrummets iordningställanderitning om den finns.

- [ ] Granskad
- Notering, inget steg: ingen bock och räknas inte som framsteg.

- **MCF0197:iordningstallande:ritning** (primär källa) – Om skyddsrummet har en ritning över hur det ska ställas iordning ska den följas.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 15

  > Om skyddsrummet har en ritning över hur det ska ställas iordning
  > ska den följas. Skulle ritning eller instruktioner saknas finns principer
  > för hur man går till väga i olika moment beskrivna på Myndigheten
  > för civilt försvars webbplats.

- **SR15:7:42** – Iordningställanderitning  
  Skyddsrum SR 15 – Handbok, PDF-sida 108

  > Enligt författningskraven i kapitel 2 ska skyddsrummet vara försett med en ritning
  > över skyddsrummet och på denna ska det finnas uppgifter om all lös utrustning som
  > tillhör skyddsrummet samt hur skyddsrummet ska ställas i ordning. Denna ritning
  > ska förvaras i skyddsrumsförrådet. Detta uppfylls med följande utförande.
  > För skyddsrummet ska det finnas en särskild iordningställanderitning. Denna handling ska innehålla all information som krävs
  > för att skyddsrummet ska kunna ställas i ordning av personer utan
  > specialkunskaper. Ritningen ska vara upprättad i skala 1:50 och så
  > långt möjligt vara fri från förkortningar och fackuttryck. Den ska
  > vara utförd på ett sådant sätt att den har god åldringsbeständighet.
  > Ritningen ska förvaras ovikt i en särskild ritningstub med märkning om vad den innehåller. Ritningstuben ska förvaras i skyddsrumsförrådet enligt 7:44.
  > Ritningen ska redovisa vilken inredning och utrustning som ska
  > demonteras respektive monteras vid skyddsrummets iordningställande. Detta ska ske genom att det på samma handling finns två
  > planritningar över skyddsrummet, en som visar läget före och en
  > som visar läget efter iordningställandet. Till respektive planritning
  > ska det finnas en kortfattad men tydlig beskrivning av de olika
  > arbetsmomenten. En instruktiv bild behöver dock ingen kompletterande text. Ritningen ska även innehålla en förteckning över allt
  > som förvaras i skyddsrumsförrådet, dvs. all lös och demonterbar
  > utrustning som tillhör skyddsrummet.
  > Den fredsinredning eller utrustning som får finnas kvar i skyddsrummet vid skyddsrumsdrift ska redovisas. Dessutom ska redovisning göras av sådan explosiv eller brandfarlig vara utanför
  > skyddsrummet som enligt 5:12 ska avlägsnas från skyddsrummets
  > närhet.
  > Det godtas att hänvisning sker på iordningställanderitningen till
  > instruktion på den detalj instruktionen avser. Instruktionen ska
  > framgå genom tydlig och beständig dekal, skylt eller annan beständig märkning som sitter direkt på respektive detalj.
  > Utförande enligt typlösning fastställd av MSB godtas.

- **SK16:4:14:01** – Skyddsrumsfunktion  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 27–29 (tryckta sidor 25–27)

  Utdrag, kontrollpunkt 01c (ordagrant):

  > 01c Iordningställanderitning finns och stämmer
  > med förhållandena i skyddsrummet.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 01c-1 Fel: Iordningställanderitning saknas.
  > Åtgärd: Ny iordningställanderitning ska upprättas.
  > Se typlösning T01-101.
  > 01c-2 Fel: Iordningställanderitning överensstämmer ej med
  > förhållandena i skyddsrummet.
  > Åtgärd: Iordningställanderitning ska justeras så att den
  > överensstämmer med förhållandena i skyddsrummet.
  > Se typlösning T01-101.
  > Typlösning: T01-101 beskriver hur iordningställande av skyddsrum
  > ska ske, hur skyltning av skyddsrummet ska ske samt hur inbyggnader i skyddsrummet får utföras.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Krav på iordningställanderitning gäller från och med
  > TB 78. För skyddsrum byggda före 1978 kan ritning ha upprättats i
  > samband med en tidigare kontroll eller förändring. Befintlig iordningställanderitning ska överensstämma med verkliga förhållanden. Felaktig ritning ska korrigeras av fastighetsägaren. Även dokumentet
  > Utrustning och iordningställande kan finnas och ska då makuleras.
  > Under perioden 1978-1992 godtogs en luftsluss för två skyddsrum för
  > skyddsrum i grupp med dubbla dörrar mellan skyddsrummen. När
  > checklistan behandlas ska det ifyllas att luftslussen är gemensam, och
  > att luftslussen ligger i det skyddsrum den ska monteras. Samma gäller
  > elcentral som under motsvarande förutsättningar kunde vara gemensam.

#### Notering `sr15.not.tips`: Skriv ut instruktionerna för iordningställandet så att de finns lätt tillgängliga.

- [ ] Granskad
- Notering, inget steg: ingen bock och räknas inte som framsteg.

- **MCF0197:iordningstallande:tips** (primär källa) – TIPS!  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 15

  > TIPS!
  > Skriv ut instruktioner för iordningställandet så att du har det
  > lätt tillgängligt om det behövs.

## Fas 1: Rensa och tillträde (`sr15.fas.rensa`)

### Steg 1. Töm skyddsrummet på det som hör till fredsanvändningen

- [ ] Granskad
- Id: `sr15.tomning`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:tomning** (primär källa) – Töm skyddsrummet på föremål och inredning som hör till användningen i fredstid.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Töm skyddsrummet på föremål och inredning som hör
  > till användningen i fredstid. Dessa får inte vara kvar vid
  > skyddsrumsdrift.

- **SK16:4:14:01** – Skyddsrumsfunktion  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 27–29 (tryckta sidor 25–27)

  Utdrag, kontrollpunkt 01a (ordagrant):

  > 01a Det är möjligt att iordningställa skyddsrummet inom två dygn.
  > 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 01a-1 Fel: Det är inte möjligt att iordningställa skyddsrummet
  > inom två dygn.
  > Åtgärd: Ovidkommande inredning ska plockas bort och
  > eventuell extra utrustning ska anskaffas i sådan omfattning att iordningställandetiden kan klaras.
  > Se typlösning T01-101.
  > Typlösning: T01-101 beskriver hur iordningställande av skyddsrum
  > ska ske, hur skyltning av skyddsrummet ska ske samt hur inbyggnader i skyddsrummet får utföras.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Det är viktigt att skyddsrummet är kontrollerbart och att
  > detta konstateras innan själva kontrollen påbörjas. Redan i kallelsen
  > till kontroll ska fastighetsägaren göras uppmärksam på detta. Det ska
  > vara trovärdigt att skyddsrummet går att ställa i ordning. Finns det t.ex.
  > tung utrustning såsom tvättmaskiner eller liknande går dessa inte att
  > bära ut. I sådana fall måste särskild utrustning för bortforsling anskaffas. Iordningställandetiden två dygn behöver dock inte ses som något
  > exakt mått utan det viktiga är att det med tillgänglig utrustning går att
  > ställa i ordning skyddsrummet inom någorlunda rimlig tid.

- **SR15:9:11** – Fredsanvändning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 118–119

  > Enligt författningskraven i kapitel 2 får ett skyddsrum endast användas på ett sådant
  > sätt i fredstid att det kan ställas i ordning för sitt ändamål inom två dygn.
  > Skyddsrummet ska vara försett med skyltar som upplyser om att det är ett skyddsrum. Detta uppfylls med följande utförande.
  > Skyddsrummet ska betraktas som en lokal för fredsanvändning
  > med en kompletterande skyddsfunktion. Denna funktion ska
  > kunna utnyttjas omedelbart och fullständigt iordningställande får
  > inte ta längre tid än två dygn. Lokalen kan fredsutnyttjas som de
  > flesta andra lokaler och det är fastighetsägaren som, med beaktande av skyddsfunktionen, bestämmer utrymmets användning
  > och utnyttjande.
  > All demonterbar utrustning som hör till skyddsfunktionen ska
  > enligt 7:44 förvaras i ett särskilt förråd. Det godtas inte att
  > skyddsrumsutrustningen används i fredstid eller tillsammans med
  > lokalens valda fredsanvändning.
  > Ett skyddsrum ska, oavsett när det är byggt, vidmakthållas i det
  > skick det byggts och godkänts i. Ändringar får inte göras i
  > skyddsrummets stomme eller installationer efter det att skyddsrummet blivit färdigställt. Om det på grund av vald eller ändrad
  > fredsanvändning behövs ändringar i skyddsrummets utformning
  > eller utrustning, får detta endast ske med beaktande av vad som
  > sägs i 9:2. Även skyddsrummets in- och utrymningsvägar omfattas
  > av kravet på vidmakthållande.
  > Fredsanvändningen av lokalen får inte bli mer komplicerad än att
  > skyddsrummets olika detaljer är åtkomliga för fortlöpande underhåll och inspektion, samt att iordningställandet enligt ovan är
  > möjligt. Det är fastighetsägarens ansvar att se till att fredsutnyttjandet efter hand inte blir så omfattande att skyddsrummet inte kan
  > ställas i ordning utan experthjälp inom två dygn.
  > Skyddsrummet ska utifrån vara skyltat med en av MSB fastställd
  > skylt, så att det framgår att det rör sig om ett skyddsrum. Detta
  > gäller alla skyddsrum och ska vara utfört enligt 7:43. Skyltningen
  > ska vara väl synlig och får inte döljas av fredsinredningen.

### Steg 2. Ta bort fredsinredningen med skyddsrummets verktyg

- [ ] Granskad
- Id: `sr15.fredsinredning`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:fredsinredning** (primär källa) – Fredsinredningen, till exempel tillfälliga innerväggar, förrådsväggar och dörrar, ska kunna tas bort med de verktyg som ingår i skyddsrumsutrustningen.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Fredsinredningen, till exempel tillfälliga innerväggar, förrådsväggar och dörrar, ska kunna tas bort med de verktyg som
  > ingår i skyddsrumsutrustningen.

- **SR15:7:41** – Grundutrustning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 105–107

  > Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning som behövs
  > för att det ska kunna ställas i ordning för sitt ändamål. Det ska också finnas toaletter
  > samt utrustning för att förvara vatten i skyddsrummet. Detta uppfylls med följande
  > utförande.
  > Skyddsrummet ska förses med en grundutrustning enligt
  > tabell 7:41a. Omfattningen av viss utrustning är beroende av hur
  > skyddsrummet utformas. Om det har en så komplicerad fredsinredning att denna inte kan demonteras med grundutrustningen,
  > ska det förses med den ytterligare utrustning som behövs.
  > Varje toalettutrymme enligt 7:14 ska förses med tre stapelbara
  > toalettkärl med förslutbara lock och en passande sittring med lock.
  > Volymen för ett enskilt kärl ska vara minst 30 liter. Kärlen ska ha
  > en normal sitthöjd och vara utförda i ett åldringsbeständigt och
  > slagtåligt material som tål upprepad invändig och utvändig
  > vattenspolning.
  > För förvaring av vatten ska skyddsrummet förses med förslutbara
  > och stapelbara förvaringskärl med en sammanlagd volym av minst
  > 10 liter per skyddsplats, dock minst 300 liter. Kärlen ska vara
  > godkända för förvaring av livsmedel samt vara utförda i ett
  > åldringsbeständigt och slagtåligt material som tål upprepad invändig och utvändig vattenspolning. Volymen för ett enskilt kärl
  > ska vara minst 50 liter och högst 100 liter. Texten ”Vattenkärl” ska
  > genom beständig märkning finnas på kärlets utsida tillsammans
  > med uppgift om kärlets volym i liter.
  > Tabell 7:41a. Grundutrustning
  > Utrustning Utförande Mängd
  > Öppningstätning Fogmassa i patroner om 0,3 liter för varje igensättning med betongelement. Fogmassan ska
  > tillhöra klass 12,5P enligt SS-ISO 11600. Tillverkningsdatum och klasstillhörighet ska vara
  > angiven genom särskild märkning på förpackningen, vilken ska vara utförd så att den förblir tät.
  > 6 patroner
  > Dörrtätning Fogmassa i patroner om 0,3 liter för varje
  > skyddsrumsdörr. Pardörr räknas som två dörrar.
  > Kvalitet på fogmassan enligt ovan.
  > 1 patron
  > Fogspruta Passande till patroner om 0,3 liter. Tåligt
  > utförande.
  > 2 st
  > Spetsig grävspade Stålblad 210x360 1 st
  > Brytspett 7 kg. Enligt SMS 1591. 1 st
  > Bräckjärn Ca 750 mm. Tåligt utförande. 1 st
  > Bågfilsställning För 300 mm blad. Tåligt utförande. 1 st
  > Bågfilsblad 300 mm av snabbstål, 24 tänder per tum.
  > Enligt SS-ISO 2336-1.
  > 6 st
  > Flatmejsel Ca 150 mm. Tåligt utförande. 1 st
  > Spetsmejsel Ca 300 mm. Tåligt utförande. 1 st
  > Polygriptång 250 mm. Enligt SS-ISO 8976. 1 st
  > Mejselhammare 1,5 kg med skaft. Tåligt utförande. 1 st
  > Verkstadsslägga 4 kg med skaft. Tåligt utförande. 1 st
  > Lina 10 m, minst φ 6 mm, brottlast minst 5 kN 1 st
  > Skiftnyckel 375 mm. Enligt SS 3469. 2 st
  > Hink 12 liter 5 st
  > Pelarnyckel Fast nyckel passande till monterbar pelares fotskruv. (Endast då monterbar pelare finns)
  > 2 st
  > Dörrnyckel Fast nyckel med vidd 36 mm, passande till
  > skyddsrumsdörren
  > 1 st
  > Mittpostnyckel Fast nyckel med vidd 30 mm, passande till
  > skyddsrumsdörrens mittpost. (Endast då dörr med
  > mittpost finns)
  > 2 st
  > Golvbrunnsnyckel
  > Vattenslang
  > Elradiatorer 1)
  > Kärl
  > Ritning
  > Fast nyckel, passande till vald golvbrunn, en för
  > varje golvbrunn
  > 10 m längd i rulle med reglerbart munstycke och
  > passande förskruvning till tappstället
  > Ska kunna hålla skyddsrummet frostfritt när det är
  > tomt och vara manuellt reglerbara, fristående och
  > med stickproppsanslutning.
  > Utförande enligt 7:41
  > Utförande enligt 7:42
  > 1 st
  > 1 st
  > Beräknas
  > Beräknas
  > Anpassas
  > 1) Krävs om utrymmet inte har fast installerad och inne i skyddsrummet manuellt
  > reglerbar uppvärmningsanordning. Infästning enligt avsnitt 6:26.

- **SR15:7:31** – Ledningar och centraler  
  Skyddsrum SR 15 – Handbok, PDF-sidor 102–103

  > Enligt författningskraven i kapitel 2 ska det i skyddsrummet finnas ett antal funktioner
  > som försörjs med elektricitet. Elinstallationerna ska via en gruppcentral vara anslutna
  > direkt till byggnadens huvudcentral. Genomföring i skyddsrummets stomme ska
  > uppfylla kraven på tålighet. Skyddsrummet ska skyltas på ett sådant sätt att tydlig
  > information för iordningställandet och driften erhålls. Detta uppfylls med följande
  > utförande.
  > Det ska finnas en gruppcentral utrustad med skydd mot jordfel
  > inne i skyddsrummet. Denna ska endast betjäna funktioner som
  > hör till skyddsrummet och får inte placeras i luftslussen. Elinstallationer ska fördelas på skilda gruppsäkringar eller personsäkerhetsbrytare så att jordfel inte kan slå ut alla förbrukare i skyddsrummet.
  > Detta innebär att eluttagen fördelas i minst två grupper, det samma
  > gäller för skyddsrumsbelysningen. Om skyddsrummet är utrustat
  > med två fläktaggregat så ska dessa inte ligga i samma grupp.
  > Samling av olika förbrukartyper i samma grupp är tillåtet.
  > Huvudledningen till skyddsrummet ska vara ansluten till särskilda
  > säkringar i byggnadens eller byggnadsdelens huvudcentral. Vid
  > passage genom skyddsrummets stomme ska täta genomföringar
  > och ledningar som kan förslutas i sådana användas. Genomföringarna ska vara certifierade för ändamålet enligt 8:12.
  > Vid den huvudcentral som betjänar skyddsrummet ska det anges
  > på gruppschema eller skylt vilket skyddsrum som avses. Skyddsrummets gruppcentral ska vara försedd med ett gruppschema, där
  > det i klartext anges var huvudcentralen är placerad.
  > Elinstallationer får vara utförda såväl utanpåliggande som infällda.
  > Dock godtas inte utanpåliggande ledningar på anslutningsytor
  > mellan monterbar luftsluss och stomme. Rör för elledning får
  > gjutas in i skyddsrummets stomme om de förläggs mellan
  > konstruktionens ytter- och innerarmering. Ingjutning ska utföras
  > enligt 6:44 och infästning av elinstallationer enligt 6:26.
  > Fasta elinstallationer får inte finnas på konstruktioner som ska tas
  > bort vid skyddsrummets iordningställande. Undantag från detta får
  > göras för redan utförda installationer i befintliga skyddsrum under
  > förutsättning att demontering kan ske på ett säkert sätt av personer
  > utan fackkunskap.

### Steg 3. Se till att in- och utrymningsvägarna är fria

- [ ] Granskad
- Id: `sr15.in-och-utrymningsvagar`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:in-och-utrymningsvagar** (primär källa) – Se till att in- och utrymningsvägarna inte är blockerade eller försämrade.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Se till att in- och utrymningsvägarna inte är blockerade
  > eller försämrade.

- **SR15:9:11** – Fredsanvändning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 118–119

  > Enligt författningskraven i kapitel 2 får ett skyddsrum endast användas på ett sådant
  > sätt i fredstid att det kan ställas i ordning för sitt ändamål inom två dygn.
  > Skyddsrummet ska vara försett med skyltar som upplyser om att det är ett skyddsrum. Detta uppfylls med följande utförande.
  > Skyddsrummet ska betraktas som en lokal för fredsanvändning
  > med en kompletterande skyddsfunktion. Denna funktion ska
  > kunna utnyttjas omedelbart och fullständigt iordningställande får
  > inte ta längre tid än två dygn. Lokalen kan fredsutnyttjas som de
  > flesta andra lokaler och det är fastighetsägaren som, med beaktande av skyddsfunktionen, bestämmer utrymmets användning
  > och utnyttjande.
  > All demonterbar utrustning som hör till skyddsfunktionen ska
  > enligt 7:44 förvaras i ett särskilt förråd. Det godtas inte att
  > skyddsrumsutrustningen används i fredstid eller tillsammans med
  > lokalens valda fredsanvändning.
  > Ett skyddsrum ska, oavsett när det är byggt, vidmakthållas i det
  > skick det byggts och godkänts i. Ändringar får inte göras i
  > skyddsrummets stomme eller installationer efter det att skyddsrummet blivit färdigställt. Om det på grund av vald eller ändrad
  > fredsanvändning behövs ändringar i skyddsrummets utformning
  > eller utrustning, får detta endast ske med beaktande av vad som
  > sägs i 9:2. Även skyddsrummets in- och utrymningsvägar omfattas
  > av kravet på vidmakthållande.
  > Fredsanvändningen av lokalen får inte bli mer komplicerad än att
  > skyddsrummets olika detaljer är åtkomliga för fortlöpande underhåll och inspektion, samt att iordningställandet enligt ovan är
  > möjligt. Det är fastighetsägarens ansvar att se till att fredsutnyttjandet efter hand inte blir så omfattande att skyddsrummet inte kan
  > ställas i ordning utan experthjälp inom två dygn.
  > Skyddsrummet ska utifrån vara skyltat med en av MSB fastställd
  > skylt, så att det framgår att det rör sig om ett skyddsrum. Detta
  > gäller alla skyddsrum och ska vara utfört enligt 7:43. Skyltningen
  > ska vara väl synlig och får inte döljas av fredsinredningen.

- **SR15:2:34** – In- och utgångar  
  Skyddsrum SR 15 – Handbok, PDF-sida 12

  > Varje dörr till skyddsrummet ska ha en karmdagbredd av minst
  > 0,9 meter och en karmdaghöjd av minst 1,9 meter. Varje öppning
  > för utrymning ska ha en karmdagbredd av minst 0,8 meter och en
  > karmdaghöjd av minst 0,8 meter.
  > Minst en dörr ska mynna ut i det fria eller i ett utrymme som inte
  > är skyddsrum. Skyddsrummet ska på ett betryggande sätt kunna
  > utrymmas till det fria på minst två av varandra oberoende ställen.

## Fas 2: Dörrar, luftsluss och reservutgång (`sr15.fas.dorrar`)

### Steg 4. Ta fram inbyggda skyddsrumsdörrar

- [ ] Granskad
- Id: `sr15.dorrar.ta-fram`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:skyddsrumsdorrar** (primär källa) – Ta fram skyddsrumsdörrar om de är inbyggda.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Ta fram skyddsrumsdörrar om de är inbyggda.

- **SK16:4:14:03** – Skyddsdörr  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 34–55 (tryckta sidor 32–53)

  Utdrag, kontrollpunkt 03a (ordagrant):

  > 03a Inklädnad möjliggör inspektion och underhåll.
  > 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 03a-1 Fel: Inklädnad är ej lätt demonterbar.
  > Åtgärd: Inklädnad ska utföras lätt demonterbar enligt
  > typlösning T03-102.
  > Mängd:
  > Typlösning: T03-102 beskriver hur en lätt demonterbar inklädnad av
  > dörr får utföras.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Dörrblad till skyddsdörr ska alltid vara monterat. En dörr
  > får kringbyggas i fredstid endast under förutsättning att kringbyggnaden görs så lätt demonterbar att dörren när som helst och utan förstörande ingrepp eller specialverktyg är åtkomlig för kontroll och fortlöpande underhåll. En dörr som går direkt till det fria ska alltid vara
  > kringbyggd på detta sätt i fredstid.
  > Hela dörren inklusive den lastupptagande funktionen, vred, tätningslister och rostskydd måste alltid kunna kontrolleras. Är en fredsdörr
  > monterad i öppningen godtas det normalt att dörren kan vridas ut
  > tillräckligt för att inspektion ska kunna ske. Om ingen fredsdörr satts in
  > i dörröppningen ska skyddsrumsdörren alltid kunna stängas helt.

### Steg 5. Montera tätningslister, tröskel och mittpost på skyddsrumsdörrarna

- [ ] Granskad
- Id: `sr15.dorrar.losa-delar`
- Gör först: Ta fram inbyggda skyddsrumsdörrar (`sr15.dorrar.ta-fram`)
- Villkor: Mittposten gäller bara pardörrar, och tröskeln bara när den är monterbar. (källa: SK16:4:14:03, MCF0197:utrustning:alla)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:03** – Skyddsdörr  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 34–55 (tryckta sidor 32–53)

  Utdrag, kontrollpunkt 03ai, 03al, 03j (ordagrant):

  > 03ai Löstagbar tröskel finns. -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 03ai-1 Fel: Löstagbar tröskel saknas.
  > Åtgärd: Löstagbar tröskel enligt typlösning T03-101 ska
  > anskaffas.
  > Mängd:
  > 03ai-2 Fel: Infästning av löstagbar tröskel fungerar ej.
  > Åtgärd: Ny infästning utförs enligt typlösning T03-203. Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske. T03-203 beskriver hur byte till monterbar tröskel vid skyddsdörr ska ske.
  > Kontroll: Dokumenterad egenkontroll (T03-101). Kvalificerad skyddsrumssakkunnig (T03-203).
  > Illustration: -
  > Kommentar: Löstagbar tröskel ska alltid förvaras i skyddsrumsförrådet.

  > 03al Tätningslist är demonterad, oskadad och
  > förvarad utan talk i förrådet.
  > -|-|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 03al-1 Fel: Tätningslist är monterad.
  > Åtgärd: Tätningslist ska demonteras och förvaras i tät
  > förpackning samt placeras i skyddsrumsförrådet. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > 03al-2 Fel: Tätningslist är defekt eller saknas.
  > Åtgärd: Ny tätningslist ska anskaffas och förvaras i tät
  > förpackning samt placeras i skyddsrumsförrådet. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > 03al-3 Fel: Tätningslist är förvarad i talk.
  > Åtgärd: Tätningslist ska förvaras i tät förpackning utan
  > talk. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Uppsatt tätningslist ska demonteras och läggas i lufttät
  > förpackning i skyddsrumsförrådet. Förvaring av tätningslist ska ske i
  > förpackning utan talk.

  > 03j Mittpost till pardörr finns och fungerar. 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 03j-1 Fel: Mittpost till pardörr saknas.
  > Åtgärd: Ny mittpost ska anskaffas och provmonteras.
  > Se typlösning T03-101. Efter kontroll demonteras
  > mittpost och placeras i skyddsrumsförrådet.
  > Mängd:
  > 03j-2 Fel: Mittpost till pardörr har fel längd.
  > Åtgärd: Mittpost ska anpassas och provmonteras.
  > Se typlösning T03-101.
  > Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Normalt räcker det med noggrann mätning för att konstatera om mittposten passar. Endast i undantagsfall ska montering
  > göras. Modifiering av mittpost ska alltid åtgärdas av certifierad tillverkare. Saknad mittpost är en U-åtgärd. Övrig åtgärd är en E-åtgärd.

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

- **SR15:7:41** – Grundutrustning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 105–107

  > Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning som behövs
  > för att det ska kunna ställas i ordning för sitt ändamål. Det ska också finnas toaletter
  > samt utrustning för att förvara vatten i skyddsrummet. Detta uppfylls med följande
  > utförande.
  > Skyddsrummet ska förses med en grundutrustning enligt
  > tabell 7:41a. Omfattningen av viss utrustning är beroende av hur
  > skyddsrummet utformas. Om det har en så komplicerad fredsinredning att denna inte kan demonteras med grundutrustningen,
  > ska det förses med den ytterligare utrustning som behövs.
  > Varje toalettutrymme enligt 7:14 ska förses med tre stapelbara
  > toalettkärl med förslutbara lock och en passande sittring med lock.
  > Volymen för ett enskilt kärl ska vara minst 30 liter. Kärlen ska ha
  > en normal sitthöjd och vara utförda i ett åldringsbeständigt och
  > slagtåligt material som tål upprepad invändig och utvändig
  > vattenspolning.
  > För förvaring av vatten ska skyddsrummet förses med förslutbara
  > och stapelbara förvaringskärl med en sammanlagd volym av minst
  > 10 liter per skyddsplats, dock minst 300 liter. Kärlen ska vara
  > godkända för förvaring av livsmedel samt vara utförda i ett
  > åldringsbeständigt och slagtåligt material som tål upprepad invändig och utvändig vattenspolning. Volymen för ett enskilt kärl
  > ska vara minst 50 liter och högst 100 liter. Texten ”Vattenkärl” ska
  > genom beständig märkning finnas på kärlets utsida tillsammans
  > med uppgift om kärlets volym i liter.
  > Tabell 7:41a. Grundutrustning
  > Utrustning Utförande Mängd
  > Öppningstätning Fogmassa i patroner om 0,3 liter för varje igensättning med betongelement. Fogmassan ska
  > tillhöra klass 12,5P enligt SS-ISO 11600. Tillverkningsdatum och klasstillhörighet ska vara
  > angiven genom särskild märkning på förpackningen, vilken ska vara utförd så att den förblir tät.
  > 6 patroner
  > Dörrtätning Fogmassa i patroner om 0,3 liter för varje
  > skyddsrumsdörr. Pardörr räknas som två dörrar.
  > Kvalitet på fogmassan enligt ovan.
  > 1 patron
  > Fogspruta Passande till patroner om 0,3 liter. Tåligt
  > utförande.
  > 2 st
  > Spetsig grävspade Stålblad 210x360 1 st
  > Brytspett 7 kg. Enligt SMS 1591. 1 st
  > Bräckjärn Ca 750 mm. Tåligt utförande. 1 st
  > Bågfilsställning För 300 mm blad. Tåligt utförande. 1 st
  > Bågfilsblad 300 mm av snabbstål, 24 tänder per tum.
  > Enligt SS-ISO 2336-1.
  > 6 st
  > Flatmejsel Ca 150 mm. Tåligt utförande. 1 st
  > Spetsmejsel Ca 300 mm. Tåligt utförande. 1 st
  > Polygriptång 250 mm. Enligt SS-ISO 8976. 1 st
  > Mejselhammare 1,5 kg med skaft. Tåligt utförande. 1 st
  > Verkstadsslägga 4 kg med skaft. Tåligt utförande. 1 st
  > Lina 10 m, minst φ 6 mm, brottlast minst 5 kN 1 st
  > Skiftnyckel 375 mm. Enligt SS 3469. 2 st
  > Hink 12 liter 5 st
  > Pelarnyckel Fast nyckel passande till monterbar pelares fotskruv. (Endast då monterbar pelare finns)
  > 2 st
  > Dörrnyckel Fast nyckel med vidd 36 mm, passande till
  > skyddsrumsdörren
  > 1 st
  > Mittpostnyckel Fast nyckel med vidd 30 mm, passande till
  > skyddsrumsdörrens mittpost. (Endast då dörr med
  > mittpost finns)
  > 2 st
  > Golvbrunnsnyckel
  > Vattenslang
  > Elradiatorer 1)
  > Kärl
  > Ritning
  > Fast nyckel, passande till vald golvbrunn, en för
  > varje golvbrunn
  > 10 m längd i rulle med reglerbart munstycke och
  > passande förskruvning till tappstället
  > Ska kunna hålla skyddsrummet frostfritt när det är
  > tomt och vara manuellt reglerbara, fristående och
  > med stickproppsanslutning.
  > Utförande enligt 7:41
  > Utförande enligt 7:42
  > 1 st
  > 1 st
  > Beräknas
  > Beräknas
  > Anpassas
  > 1) Krävs om utrymmet inte har fast installerad och inne i skyddsrummet manuellt
  > reglerbar uppvärmningsanordning. Infästning enligt avsnitt 6:26.

Källa för villkoret:

- **SK16:4:14:03** – Skyddsdörr  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 34–55 (tryckta sidor 32–53)

  Utdrag, kontrollpunkt 03ai, 03al, 03j (ordagrant):

  > 03ai Löstagbar tröskel finns. -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 03ai-1 Fel: Löstagbar tröskel saknas.
  > Åtgärd: Löstagbar tröskel enligt typlösning T03-101 ska
  > anskaffas.
  > Mängd:
  > 03ai-2 Fel: Infästning av löstagbar tröskel fungerar ej.
  > Åtgärd: Ny infästning utförs enligt typlösning T03-203. Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske. T03-203 beskriver hur byte till monterbar tröskel vid skyddsdörr ska ske.
  > Kontroll: Dokumenterad egenkontroll (T03-101). Kvalificerad skyddsrumssakkunnig (T03-203).
  > Illustration: -
  > Kommentar: Löstagbar tröskel ska alltid förvaras i skyddsrumsförrådet.

  > 03al Tätningslist är demonterad, oskadad och
  > förvarad utan talk i förrådet.
  > -|-|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 03al-1 Fel: Tätningslist är monterad.
  > Åtgärd: Tätningslist ska demonteras och förvaras i tät
  > förpackning samt placeras i skyddsrumsförrådet. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > 03al-2 Fel: Tätningslist är defekt eller saknas.
  > Åtgärd: Ny tätningslist ska anskaffas och förvaras i tät
  > förpackning samt placeras i skyddsrumsförrådet. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > 03al-3 Fel: Tätningslist är förvarad i talk.
  > Åtgärd: Tätningslist ska förvaras i tät förpackning utan
  > talk. Förpackningen märks med innehåll (antal och typ).
  > Se typlösning T03-101.
  > Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Uppsatt tätningslist ska demonteras och läggas i lufttät
  > förpackning i skyddsrumsförrådet. Förvaring av tätningslist ska ske i
  > förpackning utan talk.

  > 03j Mittpost till pardörr finns och fungerar. 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 03j-1 Fel: Mittpost till pardörr saknas.
  > Åtgärd: Ny mittpost ska anskaffas och provmonteras.
  > Se typlösning T03-101. Efter kontroll demonteras
  > mittpost och placeras i skyddsrumsförrådet.
  > Mängd:
  > 03j-2 Fel: Mittpost till pardörr har fel längd.
  > Åtgärd: Mittpost ska anpassas och provmonteras.
  > Se typlösning T03-101.
  > Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Normalt räcker det med noggrann mätning för att konstatera om mittposten passar. Endast i undantagsfall ska montering
  > göras. Modifiering av mittpost ska alltid åtgärdas av certifierad tillverkare. Saknad mittpost är en U-åtgärd. Övrig åtgärd är en E-åtgärd.

- **MCF0197:utrustning:alla** – Exempel på utrustning och installationer som ska finnas i alla skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 9

  > • Luftsluss – fast eller monterbar.
  > • Skyddsrumsdörrar, eventuellt skjutbara väggelement, och gasdörrar.
  > • Tröskel – fast eller monterbar.
  > • Reservutgång, utförd antingen med
  > betongelement eller med stållucka.
  > • Ventilationsaggregat med tillbehör.
  > • Skyddsfilter – gas- och dimfilter,
  > sandfilter eller FAG-filter.
  > • Automatisk övertrycksventil
  > – i skyddsrum med fast
  > luftsluss finns även fast
  > övertrycksventil.
  > • Stötvågsventil – en per
  > ventilationsaggregat, gäller
  > endast skyddsrum med gas- och dimfilter eller FAG-filter.
  > • Tilluftskanaler.
  > • Uppvärmningsanordning.
  > • Belysning.
  > • Tätningslister till dörrar,
  > eventuella luckor och
  > skyddsplåtar.
  > • Tappställe för vatten,
  > golvbrunn och eventuell
  > ventilgrop samt nyckel till
  > avstängningsbar golvbrunn
  > – finns inte i alla skyddsrum
  > byggda före 1961.
  > • Toalettutrymmen, toalett- och vattenkärl.
  > • Verktyg för demontering av
  > fredsinredning, iordningställande och evakuering.
  > • Monteringsanvisningar samt
  > drifts- och skötselinstruktioner.

### Steg 6. Montera splitterskyddsplåtarna på skyddsrumsdörren

- [ ] Granskad
- Id: `sr15.dorrar.splitterskydd`
- Gör först: Ta fram inbyggda skyddsrumsdörrar (`sr15.dorrar.ta-fram`)
- Villkor: Gäller när skyddsrumsdörren leder ut i det fria. (källa: MCF0197:utrustning:vissa)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:03** – Skyddsdörr  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 34–55 (tryckta sidor 32–53)

  Utdrag, kontrollpunkt 03am (ordagrant):

  > 03am Splitterskyddsplåtar är demonterade och
  > oskadade.
  > -|-|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 03am-1 Fel: Splitterskyddsplåtar är monterade.
  > Åtgärd: Splitterskyddsplåtar ska demonteras och placeras i skyddsrumsförrådet.
  > Se typlösning T03-101.
  > Mängd:
  > 03am-2 Fel: Splitterskyddsplåtar är defekta eller saknas.
  > Åtgärd: Nya splitterskyddsplåtar ska anskaffas, provmonteras samt placeras i skyddsrumsförrådet.
  > Se typlösning T03-101.
  > Mängd:
  > Typlösning: T03-101 beskriver hur skyddsdörr till skyddsrum utförts
  > under olika tidsperioder samt hur underhåll av komponenter på dörr
  > ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Splitterskyddsplåtar ska finnas till SRD-dörren då denna
  > är exponerad mot det fria. Den sammanlagda plåtarean ska täcka
  > hela dörrbladet. Beroende på konstruktion kan det även förekomma
  > monterbara skenor med skruvar.

Källa för villkoret:

- **MCF0197:utrustning:vissa** – Exempel på utrustning och installationer som ska finnas i vissa skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 10

  > • Skyddsplåtar – för att sätta
  > igen ventilation som används
  > i fredstid.
  > • Monterbara pelare med fotplåtar
  > och fast nyckel – används om
  > infästningspunkter i tak finns.
  > • Frånluftskanal – finns om
  > toalettutrymme inte har gemensam vägg med fast luftsluss.
  > • Uteluftskanal – finns i olika
  > utföranden, inte alltid en kanal
  > som monteras utan kan vara
  > ingjuten.
  > • Splitterskyddsplåt till automatisk
  > övertrycksventil – gäller skyddsrum byggda från 1974 och framåt.
  > • Splitterskyddsplåt till skyddsrumsdörr – gäller skyddsrum
  > byggda från 1992 och framåt
  > och där skyddsrumsdörren
  > leder ut i det fria.
  > • Övertrycksmätare och genomföring för övertrycksmätare
  > – gäller främst skyddsrum
  > utrustade med FAG-filter.
  > • Antenn- och telegenomföring
  > – gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Avstängningsventiler ska
  > finnas på rörledningar
  > som går genom eller till
  > skyddsrummet.
  > • Slang med strålrör – gäller
  > skyddsrum byggda från 1974
  > och framåt.
  > • Elinstallation, gruppcentral
  > och kabelgenomföringar –
  > krav på egen gruppcentral
  > gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Fånganordningar till
  > belysningsarmaturer och
  > värmeelement – gäller
  > skyddsrum byggda från
  > 1961 och framåt samt om
  > modernisering skett.
  > • Ritning över hur skyddsrummet ska ställas i ordning
  > – gäller skyddsrum byggda
  > från 1978 och framåt.

### Steg 7. Montera luftslussen

- [ ] Granskad
- Id: `sr15.luftsluss`
- Gör först: Ta fram inbyggda skyddsrumsdörrar (`sr15.dorrar.ta-fram`)
- Villkor: Gäller när luftslussen är monterbar. (källa: MCF0197:utrustning:alla)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:02** – Luftsluss  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 29–33 (tryckta sidor 27–31)

  Utdrag, kontrollpunkt 02c, 02f, 02g (ordagrant):

  > 02c Monterbar luftsluss finns vid skyddsrummets ingång.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 02c-1 Fel: Luftsluss saknas vid skyddsrummets ingång.
  > Åtgärd: Ny monterbar luftsluss ska anskaffas och
  > provmonteras. Se typlösning T02-103.
  > Typlösning: T02-103 beskriver hur luftsluss ska anordnas på vägg
  > vid ingång till skyddsrum.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Minst en luftsluss erfordras per skyddsrum. Under perioden 1978-1992 godtogs dock en luftsluss för två skyddsrum för
  > skyddsrum i grupp med dubbla dörrar mellan skyddsrummen. När
  > checklistan behandlas ska det ifyllas att luftslussen är gemensam och
  > att luftslussen ligger i det skyddsrum där den ska monteras. Nyare
  > typer av monterbar luftsluss är helt utförd i plåt. Infästningsramen till
  > dessa ska alltid sitta uppe. Monterbar luftsluss av denna modell får
  > inte anslutas mot pardörr. Finns det inga övertrycksventiler eller infästningspunkter till luftsluss vid dörr är ersättningskostnaden E, i
  > övriga fall U.

  > 02f Monteringsanvisning finns för monterbar
  > luftsluss.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 02f-1 Fel: Monteringsanvisning för monterbar luftsluss saknas.
  > Åtgärd: Ny monteringsanvisning ska anskaffas.
  > Se typlösning T02-101.
  > Typlösning: T02-101 beskriver hur luftsluss till skyddsrum utförts
  > under olika tidsperioder, samt krav på monteringsanvisningar och
  > förvaring av monterbar luftsluss.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Beroende på tillverkare finns olika typer av luftsluss. Vid
  > krav på ny monteringsanvisning ska alltid typ av befintlig luftsluss
  > anges, se märkning på den befintliga luftslussen I vissa fall finns
  > monteringsanvisningen anbringad direkt på luftslussen.

  > 02g Monterbar luftsluss är demonterad och
  > finns i förrådet.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 02g-1 Fel: Monterbar luftsluss är uppsatt.
  > Åtgärd: Luftsluss ska demonteras och läggas i skyddsrumsförrådet. Se typlösning T02-101.
  > Typlösning: T02-101 beskriver hur luftsluss till skyddsrum utförts
  > under olika tidsperioder, samt krav på monteringsanvisningar och
  > förvaring av monterbar luftsluss.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Monterbar luftsluss får ej vara monterad. Den ska ligga i
  > sin förpackning inklusive anvisningar för montering i skyddsrumsförrådet.

- **SR15:7:14** – Frånluft  
  Skyddsrum SR 15 – Handbok, PDF-sidor 98–100

  > Enligt författningskraven i kapitel 2 ska det finnas toaletter i skyddsrummet. Frånluften ska borttransporteras från skyddsrummet via toalettutrymmena och via en
  > luftsluss. Detta uppfylls med följande utförande.
  > Delsystemet för frånluft utgörs av
  > • torrklosetter
  > • luftsluss
  > • frånluftskanal
  > • genomföring genom stommen
  > • övertrycksventil
  > • splitterskydd
  > Skyddsrummet ska förses med ett utrymme för torrklosett för varje
  > påbörjat 30-tal skyddsplatser, dock minst två utrymmen. Varje
  > utrymme ska anordnas separat genom en för utrymmet samman
  > hållande stomme, där avskärmning är utförd åt alla håll och utgör
  > en sammanhållen del av utrymmets stomme. Insläpp för luft ska
  > anordnas vid golvet. Vid flera utrymmen ska dessa kunna anslutas
  > till varandra. Utförande enligt typlösning utgiven av MSB godtas.
  > Infästning ska utföras enligt 6:26.
  > Skyddsrummet ska förses med en luftsluss med en inre area om
  > minst 1,2 m2
  > . Den ska anslutas mot dörr som räknas som
  > inrymningsväg. Luftslussen ska vara utformad så att normal
  > passering inte hindras då slussning inte krävs. Om den maximala
  > arean enligt 5:22 inte överskrids ska luftslussen vara monterbar
  > och utförd i plåt eller liknande styvt material. I övriga fall ska den
  > vara fast och utförd i armerad betong. Monterbar luftsluss får inte
  > anslutas mot pardörr.
  > Mellan toalettutrymmenas överdel och luftslussen ska det anordnas en frånluftskanal. Denna ska anslutas så att det finns en
  > frånluftsöppning till varje toalettutrymme. Frånluftskanalen ska ha
  > en diameter på 160 mm. Den ska genom ett anslutningsdon
  > anslutas till luftslussen vid slussens ena sida. Luftinsläpp ska även
  > vara möjligt genom den motstående sidan i luftslussen. Utförande
  > enligt typlösning utgiven av MSB godtas.
  > Vid placering av monterbar luftsluss ska avståndet från vägghörn
  > vara tillräckligt stort för att medge montering. Anslutningsytorna
  > mellan luftslussen och väggen ska vara släta och fria från elkablar,
  > rör och dylikt.
  > I luftslussens yttervägg, dvs. skyddsrummets omslutande stomme,
  > ska det finnas genomföringar för frånluft motsvarande varje ventilationsaggregats kapacitet. Varje genomföring ska vara försedd
  > med en övertrycksventil, vilken ska placeras på motstående sida
  > till frånluftskanal så att diagonalt luftflöde genom slussen möjliggörs. Ventilens nominella luftflöde ska vara minst 300 m3
  > /h vid ett
  > högsta tryckfall av 200 Pa. Ventilerna ska placeras i nedre delen
  > av luftslussen med ett minsta inbördes centrumavstånd av 300 mm
  > och med centrum minst 600 mm över golv. Genomföringen ska
  > vara försedd med ett splitterskydd på utsidan av stommen.
  > Luftslussen, övertrycksventilen, genomföringen och splitterskyddet ska vara certifierade för ändamålet enligt 8:12. Infästning ska
  > utföras enligt 6:26.

Källa för villkoret:

- **MCF0197:utrustning:alla** – Exempel på utrustning och installationer som ska finnas i alla skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 9

  > • Luftsluss – fast eller monterbar.
  > • Skyddsrumsdörrar, eventuellt skjutbara väggelement, och gasdörrar.
  > • Tröskel – fast eller monterbar.
  > • Reservutgång, utförd antingen med
  > betongelement eller med stållucka.
  > • Ventilationsaggregat med tillbehör.
  > • Skyddsfilter – gas- och dimfilter,
  > sandfilter eller FAG-filter.
  > • Automatisk övertrycksventil
  > – i skyddsrum med fast
  > luftsluss finns även fast
  > övertrycksventil.
  > • Stötvågsventil – en per
  > ventilationsaggregat, gäller
  > endast skyddsrum med gas- och dimfilter eller FAG-filter.
  > • Tilluftskanaler.
  > • Uppvärmningsanordning.
  > • Belysning.
  > • Tätningslister till dörrar,
  > eventuella luckor och
  > skyddsplåtar.
  > • Tappställe för vatten,
  > golvbrunn och eventuell
  > ventilgrop samt nyckel till
  > avstängningsbar golvbrunn
  > – finns inte i alla skyddsrum
  > byggda före 1961.
  > • Toalettutrymmen, toalett- och vattenkärl.
  > • Verktyg för demontering av
  > fredsinredning, iordningställande och evakuering.
  > • Monteringsanvisningar samt
  > drifts- och skötselinstruktioner.

### Steg 8. Montera betongelementen i reservutgången

- [ ] Granskad
- Id: `sr15.reservutgang`
- Gör först: –
- Villkor: Gäller när reservutgången är utförd med betongelement. (källa: MCF0197:utrustning:alla)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:08** – Igensättning för reservutgång  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 89–98 (tryckta sidor 87–96)

  Utdrag, kontrollpunkt 08e, 08g (ordagrant):

  > 08e Rätt typ och antal av betongelement finns. -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 08e-1 Fel: Betongelement är av fel typ eller saknas.
  > Åtgärd: Nytt certifierat betongelement enligt typlösning
  > T08-101 ska anskaffas och provmonteras.
  > Mängd:
  > Typlösning: T08-101 beskriver hur öppning för reservutgång till
  > skyddsrum ut-förts samt hur underhåll av ingående komponenter ska
  > ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Elementen ska passa i och fylla ut karmöppningen.

  > 08g Betongelement med tillbehör är demonterade och förvarade i skyddsrumsförrådet.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 08g-1 Fel: Betongelement, fördelningsbalk, skruvar, muttrar
  > och träkilar är ej demonterade.
  > Åtgärd: Betongelement, fördelningsbalk, skruvar, muttrar och träkilar ska demonteras och placeras i skyddsrumsförrådet. Se typlösning T08-101.
  > Typlösning: T08-101 beskriver hur öppning för reservutgång till
  > skyddsrum utförts samt hur underhåll av ingående komponenter ska
  > ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Fogade element på in- och utsida skyddsrum typ 2 samt
  > motfyllda betongelement i skyddsrum typ 2 får vara kvar. Övriga,
  > inklusive betongelement i skyddsrum typ 3, får ej vara monterade utan
  > ska demonteras. Betongelementen inklusive övriga tillbehör ska
  > förvaras i skyddsrumsförrådet.

- **SR15:7:41** – Grundutrustning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 105–107

  > Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning som behövs
  > för att det ska kunna ställas i ordning för sitt ändamål. Det ska också finnas toaletter
  > samt utrustning för att förvara vatten i skyddsrummet. Detta uppfylls med följande
  > utförande.
  > Skyddsrummet ska förses med en grundutrustning enligt
  > tabell 7:41a. Omfattningen av viss utrustning är beroende av hur
  > skyddsrummet utformas. Om det har en så komplicerad fredsinredning att denna inte kan demonteras med grundutrustningen,
  > ska det förses med den ytterligare utrustning som behövs.
  > Varje toalettutrymme enligt 7:14 ska förses med tre stapelbara
  > toalettkärl med förslutbara lock och en passande sittring med lock.
  > Volymen för ett enskilt kärl ska vara minst 30 liter. Kärlen ska ha
  > en normal sitthöjd och vara utförda i ett åldringsbeständigt och
  > slagtåligt material som tål upprepad invändig och utvändig
  > vattenspolning.
  > För förvaring av vatten ska skyddsrummet förses med förslutbara
  > och stapelbara förvaringskärl med en sammanlagd volym av minst
  > 10 liter per skyddsplats, dock minst 300 liter. Kärlen ska vara
  > godkända för förvaring av livsmedel samt vara utförda i ett
  > åldringsbeständigt och slagtåligt material som tål upprepad invändig och utvändig vattenspolning. Volymen för ett enskilt kärl
  > ska vara minst 50 liter och högst 100 liter. Texten ”Vattenkärl” ska
  > genom beständig märkning finnas på kärlets utsida tillsammans
  > med uppgift om kärlets volym i liter.
  > Tabell 7:41a. Grundutrustning
  > Utrustning Utförande Mängd
  > Öppningstätning Fogmassa i patroner om 0,3 liter för varje igensättning med betongelement. Fogmassan ska
  > tillhöra klass 12,5P enligt SS-ISO 11600. Tillverkningsdatum och klasstillhörighet ska vara
  > angiven genom särskild märkning på förpackningen, vilken ska vara utförd så att den förblir tät.
  > 6 patroner
  > Dörrtätning Fogmassa i patroner om 0,3 liter för varje
  > skyddsrumsdörr. Pardörr räknas som två dörrar.
  > Kvalitet på fogmassan enligt ovan.
  > 1 patron
  > Fogspruta Passande till patroner om 0,3 liter. Tåligt
  > utförande.
  > 2 st
  > Spetsig grävspade Stålblad 210x360 1 st
  > Brytspett 7 kg. Enligt SMS 1591. 1 st
  > Bräckjärn Ca 750 mm. Tåligt utförande. 1 st
  > Bågfilsställning För 300 mm blad. Tåligt utförande. 1 st
  > Bågfilsblad 300 mm av snabbstål, 24 tänder per tum.
  > Enligt SS-ISO 2336-1.
  > 6 st
  > Flatmejsel Ca 150 mm. Tåligt utförande. 1 st
  > Spetsmejsel Ca 300 mm. Tåligt utförande. 1 st
  > Polygriptång 250 mm. Enligt SS-ISO 8976. 1 st
  > Mejselhammare 1,5 kg med skaft. Tåligt utförande. 1 st
  > Verkstadsslägga 4 kg med skaft. Tåligt utförande. 1 st
  > Lina 10 m, minst φ 6 mm, brottlast minst 5 kN 1 st
  > Skiftnyckel 375 mm. Enligt SS 3469. 2 st
  > Hink 12 liter 5 st
  > Pelarnyckel Fast nyckel passande till monterbar pelares fotskruv. (Endast då monterbar pelare finns)
  > 2 st
  > Dörrnyckel Fast nyckel med vidd 36 mm, passande till
  > skyddsrumsdörren
  > 1 st
  > Mittpostnyckel Fast nyckel med vidd 30 mm, passande till
  > skyddsrumsdörrens mittpost. (Endast då dörr med
  > mittpost finns)
  > 2 st
  > Golvbrunnsnyckel
  > Vattenslang
  > Elradiatorer 1)
  > Kärl
  > Ritning
  > Fast nyckel, passande till vald golvbrunn, en för
  > varje golvbrunn
  > 10 m längd i rulle med reglerbart munstycke och
  > passande förskruvning till tappstället
  > Ska kunna hålla skyddsrummet frostfritt när det är
  > tomt och vara manuellt reglerbara, fristående och
  > med stickproppsanslutning.
  > Utförande enligt 7:41
  > Utförande enligt 7:42
  > 1 st
  > 1 st
  > Beräknas
  > Beräknas
  > Anpassas
  > 1) Krävs om utrymmet inte har fast installerad och inne i skyddsrummet manuellt
  > reglerbar uppvärmningsanordning. Infästning enligt avsnitt 6:26.

Källa för villkoret:

- **MCF0197:utrustning:alla** – Exempel på utrustning och installationer som ska finnas i alla skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 9

  > • Luftsluss – fast eller monterbar.
  > • Skyddsrumsdörrar, eventuellt skjutbara väggelement, och gasdörrar.
  > • Tröskel – fast eller monterbar.
  > • Reservutgång, utförd antingen med
  > betongelement eller med stållucka.
  > • Ventilationsaggregat med tillbehör.
  > • Skyddsfilter – gas- och dimfilter,
  > sandfilter eller FAG-filter.
  > • Automatisk övertrycksventil
  > – i skyddsrum med fast
  > luftsluss finns även fast
  > övertrycksventil.
  > • Stötvågsventil – en per
  > ventilationsaggregat, gäller
  > endast skyddsrum med gas- och dimfilter eller FAG-filter.
  > • Tilluftskanaler.
  > • Uppvärmningsanordning.
  > • Belysning.
  > • Tätningslister till dörrar,
  > eventuella luckor och
  > skyddsplåtar.
  > • Tappställe för vatten,
  > golvbrunn och eventuell
  > ventilgrop samt nyckel till
  > avstängningsbar golvbrunn
  > – finns inte i alla skyddsrum
  > byggda före 1961.
  > • Toalettutrymmen, toalett- och vattenkärl.
  > • Verktyg för demontering av
  > fredsinredning, iordningställande och evakuering.
  > • Monteringsanvisningar samt
  > drifts- och skötselinstruktioner.

## Fas 3: Ventilation och filter (`sr15.fas.ventilation`)

#### Notering `sr15.not.tathet`: Skyddsrummet behöver bli tätt för att övertryck ska uppnås.

- [ ] Granskad
- Notering, inget steg: ingen bock och räknas inte som framsteg.

- **MCF0197:iordningstallande:tathet** (primär källa) – För att övertryck ska uppnås i skyddsrummet är det viktigt att skyddsrummet blir tätt.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 15

  > För att övertryck ska uppnås i skyddsrummet är det viktigt att
  > skyddsrummet blir tätt. Vid skyddsrumsdrift uppstår övertryck
  > i skyddsrummet och de automatiska övertrycksventilerna öppnas
  > så att förbrukad luft kan släppas ut.

### Steg 9. Montera ventilationsaggregatet och skyddsfiltret

- [ ] Granskad
- Id: `sr15.ventilation.aggregat`
- Gör först: Töm skyddsrummet på det som hör till fredsanvändningen (`sr15.tomning`)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SR15:7:13** – Luftbehandling  
  Skyddsrum SR 15 – Handbok, PDF-sidor 97–98

  > Enligt författningskraven i kapitel 2 ska det finnas utrustning för lufttillförsel och
  > denna ska vara eldriven samt även kunna drivas manuellt eller med reservkraft.
  > Kvaliteten på luften inne i skyddsrummet ska uppfylla angivna krav. Luft som tillförs
  > skyddsrummet ska kunna renas och övertrycket relativt atmosfärstrycket ska kunna
  > avläsas inne i skyddsrummet. Detta uppfylls med följande utförande.
  > Varje delsystem för luftbehandling utgörs av
  > • ventilationsaggregat
  > • filter
  > • anslutningsslangar
  > • övertrycksmätare
  > • fördelningsledning
  > För varje påbörjat 60-tal skyddsplatser ska det installeras ett ventilationsaggregat som ger den krävda luftkvaliteten inne i skyddsrummet. Aggregatet ska ha en luftkapacitet för 60 personer. Luftkapaciteten per person ska med inkopplat filter vara minst
  > 2,5 m3
  > /h. Aggregatet ska placeras så att fritt avstånd åt sidorna och
  > framför aggregatet är minst 1,0 m. Infästning i golvet godtas inte.
  > Aggregatet med tillhörande infästning ska vara certifierat för
  > ändamålet enligt 8:12.
  > Varje ventilationsaggregat ska förses med ett skyddsfilter som är
  > anpassat till aggregatets kapacitet. Detta ska bestå av förfilter,
  > aerosolfilter och gasfilter, vilka kan vara separata enheter eller
  > integrerade till en samlad filterenhet. Skyddsfiltret ska kunna rena
  > den inkommande luften från damm samt kemiska och biologiska
  > stridsmedel. Det ska kunna kopplas in på ventilationsaggregatets
  > sugsida. Skyddsfiltret ska anslutas till stötvågsventilen och ventilationsaggregatet med två flexibla slangar som är täta mot kemiska
  > och biologiska stridsmedel. Utrustningen ska vara certifierad för
  > sitt ändamål enligt 8:12. Utförande ska ske enligt fastställda typlösningar respektive komponentlösningar utgivna av MSB.
  > Varje ventilationsaggregat ska på trycksidan förses med en tilluftskanal med tilluftsdon för fördelning av luft i skyddsrummet. Kanalen ska placeras på vägg närmast taket och ge en jämn fördelning
  > av luften i skyddsrummet.
  > Tilluftskanalen ska ha en inre tvärsnittsarea som minst motsvarar
  > ett rör med innerdiametern 100 mm. Anslutningen mellan kanalen
  > och ventilationsaggregatet ska utföras med en flexibel slang med
  > god beständighet. Tilluftsdonen ska beräknas för en luftmängd av
  > 2,5 m3 per timma och kvadratmeter vistelsearea. Utförande enligt
  > typlösning utgiven av MSB godtas. Infästning ska utföras enligt
  > 6:26.
  > Övertrycksmätare ska finnas i skyddsrummet. En sådan ska anslutas med en högst 0,5 m lång slang till ett mätrör som via en
  > genomföring i skyddsrummets stomme har förbindelse med luften
  > utanför skyddsrummet. Mätröret ska utföras av koppar med
  > dimensionen Dy6. Rör och slang ska kunna dräneras. Utrustningen
  > ska betraktas som lös utrustning och vara förvarad i
  > skyddsrumsförrådet i fredstid. Genomföringen genom stommen
  > ska vara utförd och skyltad i enlighet med vad som sägs i 7:33.
  > Placeringen av övertrycksmätaren i skyddsrummet är valfri förutsatt att den är lätt avläsbar. Den får dock inte placeras i luftslussen
  > eller i toalettutrymmena. Utrustningen ska vara certifierad för
  > ändamålet enligt 8:12.

- **SK16:4:14:13** – Ventilationsaggregat  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 119–128 (tryckta sidor 117–126)

  Utdrag, kontrollpunkt 13c, 13d, 13m (ordagrant):

  > 13c Drifts- och skötselinstruktion finns. 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 13c-1 Fel: Drifts- och skötselinstruktion saknas.
  > Åtgärd: Ny drifts- och skötselinstruktion ska anskaffas.
  > Se typlösning T13-101.
  > Typlösning: T13-101 beskriver hur ventilationsaggregat utförts samt
  > hur under-håll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Det finns olika typer och storlekar av ventilationsaggregat. Vid saknad drifts- och skötselinstruktion ska typ av ventilationsaggregat noteras. Det ska finnas minst en drifts- och skötselinstruktion
  > per skyddsrum och typ av aggregat. Instruktion för montage av ventilationsaggregat typ 3 är normalt klistrad på aggregatet.

  > 13d Ventilationsaggregat är ihopmonterat. 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 13d-1 Fel: Ventilationsaggregat är ej ihopmonterat.
  > Åtgärd: Ventilationsaggregat ska monteras ihop och
  > provas. Se typlösning T13-101.
  > Mängd:
  > Typlösning: T13-101 beskriver hur ventilationsaggregat utförts samt
  > hur under-håll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Ventilationsaggregatet ska alltid vara hopmonterat, och
  > om möjligt vara förvarat i skyddsrumsförrådet.

  > 13m Varje ventilationsaggregat har skyddsfilter
  > typ FAG med godkännandemärkning.
  > 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 13m-1 Fel: Filter saknas.
  > Åtgärd: Nytt skyddsfilter ska anskaffas. Se typlösning
  > T13-101.
  > Mängd:
  > 13m-2 Fel: Skyddsfilter av typ FAG har inte godkännandemärkning.
  > Åtgärd: Nytt skyddsfilter ska anskaffas. Se typlösning
  > T13-101.
  > Mängd:
  > 13m-3 Fel: Skyddsfilter är av typ gas- och dimfilter.
  > Åtgärd: Nytt skyddsfilter enligt typlösning T13-103 ska
  > anskaffas.
  > Mängd:
  > 13m-4 Fel: Skyddsfilter är av typ sandfilter.
  > Åtgärd: Sandfilter ska ersättas med nytt filter enligt
  > typlösning T13-104.
  > Mängd:
  > Typlösning: T13-101 beskriver hur ventilationsaggregat utförts samt
  > hur under-håll av ingående komponenter ska ske. T13-103 beskriver
  > hur utbyte av gas- och dimfilter ska utföras. T13-104 beskriver hur
  > utbyte av sandfilter ska utföras.
  > Kontroll: Dokumenterad egenkontroll (T13-101, T13-103). Kvalificerad
  > skyddsrumssakkunnig (T13-104).
  > Illustration: -
  > Kommentar: För skyddsrum typ S7 och Askr renas luften med hjälp av
  > speciella gas- och dimfilter. Till varje fläkt finns minst två styck av varje
  > filter. Denna typ av luftrening är inte längre godkänd. Detta innebär att
  > finns gas- och dimfilter ska dessa bytas till filter typ FAG. De gamla
  > filtren ska destrueras. Med FAG-filter menas ett filter bestående av ett
  > förfilter, ett areosolfilter samt ett gasfilter. De tre delfiltren är samlade i
  > en gemensam konstruktion.
  > Skyddsrum typ Nskr samt delvis TB74 har sandfilter. Med sandfilter
  > menas att luft tas in utifrån, får passera genom ett utrymme med sand,
  > beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas
  > in i skyddsrummet till ventilationsaggregatet och fördelas i skyddsrummet. Även dessa filter ska bytas till typ FAG.
  > Antalet ventilationsaggregat bestäms av kapaciteten på aktuellt filter.
  > Ventilationsaggregat med kapaciteten 1,2 och 2,4 m3
  > /min motsvarar
  > behovet för 50 respektive 100 personer för skyddsrum typ 1. Aggregat
  > typ 2,4 m3
  > /min innehåller två uppsättningar filter. I vissa fall har gas- och dimfilter utbytts mot nytt filter med kapaciteten 75 m3
  > /h. Ett sådant
  > filter har kapaciteten 50 personer/filter. För skyddsrum typ 2 (typ Nskr
  > och TB74) krävs vid utbyte av sandfilter till skyddsfilter ett utbytesfilter
  > med kapaciteten 150 m3
  > /h per 100 platser med tillhörande aggregat.
  > För övriga skyddsrum typ 2 och 3 krävs ett filter med kapaciteten 150
  > m3
  > /h per 60 platser med tillhörande aggregat. Reservfilter som tidigare
  > i vissa fall krävdes behövs inte. Detta är föranlett av att de nya filtren
  > försetts med förfilter.
  > Godkännandemärkning framgår av märkning på filtret, antingen
  > genom godkännande av Försvarets Forskningsanstalt, genom ett
  > certifieringsnummer från Räddningsverket eller genom ett SRG-nummer. Skyddsfilter typ gas- och dimfilter utgör alltid ett fel. För
  > skyddsrum typ 1 ska alltid ett nytt filter (75 m3
  > /h) per aggregat med 1,2
  > m3
  > /min, och två filter per aggregat med 2,4 m3
  > /min anskaffas enligt
  > typlösning. Eventuella gamla filter ska tas om hand enligt typlösning.
  > Byte av gas- och dimfilter till FAG-filter är en E-åtgärd. Sandfilter utgör
  > alltid ett fel. Skyddsfilter typ sandfilter ska alltid ersättas med nytt filter
  > (150 m3
  > /h) enligt typlösning. Byte av sandfilter till FAG-filter är en E-åtgärd.

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

### Steg 10. Montera tilluftskanalen

- [ ] Granskad
- Id: `sr15.ventilation.tilluftskanal`
- Gör först: Montera ventilationsaggregatet och skyddsfiltret (`sr15.ventilation.aggregat`)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SR15:7:13** – Luftbehandling  
  Skyddsrum SR 15 – Handbok, PDF-sidor 97–98

  > Enligt författningskraven i kapitel 2 ska det finnas utrustning för lufttillförsel och
  > denna ska vara eldriven samt även kunna drivas manuellt eller med reservkraft.
  > Kvaliteten på luften inne i skyddsrummet ska uppfylla angivna krav. Luft som tillförs
  > skyddsrummet ska kunna renas och övertrycket relativt atmosfärstrycket ska kunna
  > avläsas inne i skyddsrummet. Detta uppfylls med följande utförande.
  > Varje delsystem för luftbehandling utgörs av
  > • ventilationsaggregat
  > • filter
  > • anslutningsslangar
  > • övertrycksmätare
  > • fördelningsledning
  > För varje påbörjat 60-tal skyddsplatser ska det installeras ett ventilationsaggregat som ger den krävda luftkvaliteten inne i skyddsrummet. Aggregatet ska ha en luftkapacitet för 60 personer. Luftkapaciteten per person ska med inkopplat filter vara minst
  > 2,5 m3
  > /h. Aggregatet ska placeras så att fritt avstånd åt sidorna och
  > framför aggregatet är minst 1,0 m. Infästning i golvet godtas inte.
  > Aggregatet med tillhörande infästning ska vara certifierat för
  > ändamålet enligt 8:12.
  > Varje ventilationsaggregat ska förses med ett skyddsfilter som är
  > anpassat till aggregatets kapacitet. Detta ska bestå av förfilter,
  > aerosolfilter och gasfilter, vilka kan vara separata enheter eller
  > integrerade till en samlad filterenhet. Skyddsfiltret ska kunna rena
  > den inkommande luften från damm samt kemiska och biologiska
  > stridsmedel. Det ska kunna kopplas in på ventilationsaggregatets
  > sugsida. Skyddsfiltret ska anslutas till stötvågsventilen och ventilationsaggregatet med två flexibla slangar som är täta mot kemiska
  > och biologiska stridsmedel. Utrustningen ska vara certifierad för
  > sitt ändamål enligt 8:12. Utförande ska ske enligt fastställda typlösningar respektive komponentlösningar utgivna av MSB.
  > Varje ventilationsaggregat ska på trycksidan förses med en tilluftskanal med tilluftsdon för fördelning av luft i skyddsrummet. Kanalen ska placeras på vägg närmast taket och ge en jämn fördelning
  > av luften i skyddsrummet.
  > Tilluftskanalen ska ha en inre tvärsnittsarea som minst motsvarar
  > ett rör med innerdiametern 100 mm. Anslutningen mellan kanalen
  > och ventilationsaggregatet ska utföras med en flexibel slang med
  > god beständighet. Tilluftsdonen ska beräknas för en luftmängd av
  > 2,5 m3 per timma och kvadratmeter vistelsearea. Utförande enligt
  > typlösning utgiven av MSB godtas. Infästning ska utföras enligt
  > 6:26.
  > Övertrycksmätare ska finnas i skyddsrummet. En sådan ska anslutas med en högst 0,5 m lång slang till ett mätrör som via en
  > genomföring i skyddsrummets stomme har förbindelse med luften
  > utanför skyddsrummet. Mätröret ska utföras av koppar med
  > dimensionen Dy6. Rör och slang ska kunna dräneras. Utrustningen
  > ska betraktas som lös utrustning och vara förvarad i
  > skyddsrumsförrådet i fredstid. Genomföringen genom stommen
  > ska vara utförd och skyltad i enlighet med vad som sägs i 7:33.
  > Placeringen av övertrycksmätaren i skyddsrummet är valfri förutsatt att den är lätt avläsbar. Den får dock inte placeras i luftslussen
  > eller i toalettutrymmena. Utrustningen ska vara certifierad för
  > ändamålet enligt 8:12.

- **SK16:4:14:14** – Tilluftskanal  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 128–130 (tryckta sidor 126–128)

  Utdrag, kontrollpunkt 14a, 14b (ordagrant):

  > 14a Tilluftskanal för jämn fördelning av luft i
  > skyddsrummet finns.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 14a-1 Fel: Tilluftskanal saknas.
  > Åtgärd: Ny tilluftskanal ska anordnas enligt typlösning
  > T14-102.
  > Mängd:
  > 14a-2 Fel: För få tilluftsdon i tilluftskanal.
  > Åtgärd: Nytt tilluftsdon ska anordnas enligt typlösning
  > T14-103.
  > Mängd:
  > 14a-3 Fel: För många tilluftsdon i tilluftskanal.
  > Åtgärd: Tilluftsdon ska sättas igen enligt typlösning
  > T14-104.
  > Mängd:
  > 14a-4 Fel: För kort tilluftskanal.
  > Åtgärd: Tilluftskanal ska förlängas enligt typlösning
  > T14-105.
  > Mängd:
  > Typlösning: T14-102 beskriver hur ny tilluftskanal ska utföras. T14-
  > 103 beskriver hur befintlig tilluftskanal med för litet antal tilluftsdon
  > åtgärdas. T14-104 beskriver hur befintlig tilluftskanal med för många
  > tillufts-don åtgärdas. T14-105 beskriver hur för kort tilluftskanal ska
  > åtgärdas.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Skyddsrum ska ha tilluftskanal och don anpassade till
  > skyddsrummets utformning. Är antalet don för få eller kanal för kort
  > ska komplettering ske. Är antalet don för många eller kanal för lång
  > reduceras antalet. En sammanställning av antalet personer per
  > tilluftsdon och donets storlek visas nedan i tabell. Beträffande splitterskyddsrum se kontrollpunkt 13b. Om antalet platser är fler än 20-25 st
  > ska ny tilluftskanal anordnas. För små skyddsrum, mindre än 20-25
  > platser, behövs ej tilluftskanal.
  > Antal personer
  > per tilluftsdon
  > Diameter
  > tilluftsdon vid
  > rör (mm)
  > Diameter vid
  > utblåsning
  > (mm)
  > Längd
  > tillluftsdon
  > (mm)
  > 10 55 35 55
  > 20 80 50 80
  > 30 90 60 90

  > 14b Tilluftskanals ände är försluten eller försedd med tilluftsdon.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 14b-1 Fel: Tilluftskanals ände är öppen.
  > Åtgärd: Kanalens ände ska tillslutas enligt typlösning
  > T14-101.
  > Mängd:
  > Typlösning: T14-101 beskriver hur tilluftskanal utförs samt hur underhåll av in-gående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Om änden inte är försluten eller försedd med tilluftsdon
  > kommer huvuddelen av luft att strömma ut där. Detta ger ingen jämn
  > fördelning av luften.

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

### Steg 11. Montera övertrycksmätaren

- [ ] Granskad
- Id: `sr15.ventilation.overtrycksmatare`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SR15:7:13** – Luftbehandling  
  Skyddsrum SR 15 – Handbok, PDF-sidor 97–98

  > Enligt författningskraven i kapitel 2 ska det finnas utrustning för lufttillförsel och
  > denna ska vara eldriven samt även kunna drivas manuellt eller med reservkraft.
  > Kvaliteten på luften inne i skyddsrummet ska uppfylla angivna krav. Luft som tillförs
  > skyddsrummet ska kunna renas och övertrycket relativt atmosfärstrycket ska kunna
  > avläsas inne i skyddsrummet. Detta uppfylls med följande utförande.
  > Varje delsystem för luftbehandling utgörs av
  > • ventilationsaggregat
  > • filter
  > • anslutningsslangar
  > • övertrycksmätare
  > • fördelningsledning
  > För varje påbörjat 60-tal skyddsplatser ska det installeras ett ventilationsaggregat som ger den krävda luftkvaliteten inne i skyddsrummet. Aggregatet ska ha en luftkapacitet för 60 personer. Luftkapaciteten per person ska med inkopplat filter vara minst
  > 2,5 m3
  > /h. Aggregatet ska placeras så att fritt avstånd åt sidorna och
  > framför aggregatet är minst 1,0 m. Infästning i golvet godtas inte.
  > Aggregatet med tillhörande infästning ska vara certifierat för
  > ändamålet enligt 8:12.
  > Varje ventilationsaggregat ska förses med ett skyddsfilter som är
  > anpassat till aggregatets kapacitet. Detta ska bestå av förfilter,
  > aerosolfilter och gasfilter, vilka kan vara separata enheter eller
  > integrerade till en samlad filterenhet. Skyddsfiltret ska kunna rena
  > den inkommande luften från damm samt kemiska och biologiska
  > stridsmedel. Det ska kunna kopplas in på ventilationsaggregatets
  > sugsida. Skyddsfiltret ska anslutas till stötvågsventilen och ventilationsaggregatet med två flexibla slangar som är täta mot kemiska
  > och biologiska stridsmedel. Utrustningen ska vara certifierad för
  > sitt ändamål enligt 8:12. Utförande ska ske enligt fastställda typlösningar respektive komponentlösningar utgivna av MSB.
  > Varje ventilationsaggregat ska på trycksidan förses med en tilluftskanal med tilluftsdon för fördelning av luft i skyddsrummet. Kanalen ska placeras på vägg närmast taket och ge en jämn fördelning
  > av luften i skyddsrummet.
  > Tilluftskanalen ska ha en inre tvärsnittsarea som minst motsvarar
  > ett rör med innerdiametern 100 mm. Anslutningen mellan kanalen
  > och ventilationsaggregatet ska utföras med en flexibel slang med
  > god beständighet. Tilluftsdonen ska beräknas för en luftmängd av
  > 2,5 m3 per timma och kvadratmeter vistelsearea. Utförande enligt
  > typlösning utgiven av MSB godtas. Infästning ska utföras enligt
  > 6:26.
  > Övertrycksmätare ska finnas i skyddsrummet. En sådan ska anslutas med en högst 0,5 m lång slang till ett mätrör som via en
  > genomföring i skyddsrummets stomme har förbindelse med luften
  > utanför skyddsrummet. Mätröret ska utföras av koppar med
  > dimensionen Dy6. Rör och slang ska kunna dräneras. Utrustningen
  > ska betraktas som lös utrustning och vara förvarad i
  > skyddsrumsförrådet i fredstid. Genomföringen genom stommen
  > ska vara utförd och skyltad i enlighet med vad som sägs i 7:33.
  > Placeringen av övertrycksmätaren i skyddsrummet är valfri förutsatt att den är lätt avläsbar. Den får dock inte placeras i luftslussen
  > eller i toalettutrymmena. Utrustningen ska vara certifierad för
  > ändamålet enligt 8:12.

- **SK16:4:14:15** – Övertrycksmätare  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 130–132 (tryckta sidor 128–130)

  Utdrag, kontrollpunkt 15a, 15b (ordagrant):

  > 15a Övertrycksmätare finns, är oskadad samt
  > är av godkänd typ.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 15a-1 Fel: Övertrycksmätare saknas, är skadad eller ej avläsbar.
  > Åtgärd: Ny övertrycksmätare ska anskaffas.
  > Se typlösning T15-101.
  > 15a-2 Fel: Övertrycksmätare är inte av godkänd typ.
  > Åtgärd: Ny övertrycksmätare ska anskaffas.
  > Se typlösning T15-101.
  > Typlösning: T15-101 beskriver funktion på övertrycksmätare samt
  > hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 15.1
  > Kommentar: Att övertrycksmätaren är godkänd framgår av godkännandemärkning, antingen av Försvarets Forskningsanstalt, genom ett
  > certifieringsnummer från Räddningsverket eller genom ett SRG-nummer från Myndigheten för samhällsskydd och beredskap. Generellt
  > krav på övertrycksmätare gäller för skyddsrum typ 2 och 3 där ventilationssystem av typ FAG finns. Detta system infördes som alternativ
  > till sandfilter i Nskr-bestämmelserna 1972. Det finns olika typer av
  > övertrycksmätare. Komplett övertrycksmätare ska bestå av mätare,
  > slang, kopparrör och vätska. Övertrycksmätare med tillbehör ska ligga
  > i gemensam förpackning i skyddsrumsförrådet. Övertrycksmätaren får
  > inte vara använd, Med detta menas att den inte får vara missfärgad av
  > mätvätska eller i övrigt vara skadad.

  > 15b Mätrör, slang och vätska finns. -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 15b-1 Fel: Mätrör av metall saknas.
  > Åtgärd: Nytt mätrör ska anskaffas. Se typlösning
  > T15-101.
  > 15b-2 Fel: Slang saknas.
  > Åtgärd: Ny slang ska anskaffas. Se typlösning
  > T15-101.
  > 15b-3 Fel: Vätska saknas.
  > Åtgärd: Ny vätska ska anskaffas. Se typlösning
  > T15-101.
  > Typlösning: T15-101 beskriver funktion på övertrycksmätare samt
  > hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Flaskan med påfyllningsvätska får inte vara öppnad. Om
  > så är fallet ska ny flaska anskaffas. Beträffande förvaring, se kontrollpunkt 15c.

### Steg 12. Sätt igen fredsventilationen med skyddsplåtarna

- [ ] Granskad
- Id: `sr15.ventilation.skyddsplatar`
- Gör först: –
- Villkor: Gäller när skyddsrummet har skyddsplåtar. (källa: MCF0197:utrustning:vissa)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:09** – Genomföring med skyddsplåt  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 98–107 (tryckta sidor 96–105)

  Utdrag, kontrollpunkt 09d, 09l (ordagrant):

  > 09d Skyddsplåt finns och passar till genomföring.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 09d-1 Fel: Skyddsplåt saknas.
  > Åtgärd: Ny skyddsplåt ska anskaffas, provmonteras
  > och läggas i gemensam förpackning och placeras i
  > skyddsrumsförrådet. Före beställning kontrolleras så
  > att gängning passar. Förpackningen märks med innehåll (antal och typ). Se typlösning T09-101.
  > Mängd:
  > 09d-2 Fel: Skyddsplåt passar inte till infästningsskruvar.
  > Åtgärd: Ny skyddsplåt ska anskaffas, provmonteras
  > och läggas i gemensam förpackning och placeras i
  > skyddsrumsförrådet. Före beställning kontrolleras så
  > att gängning passar. Förpackningen märks med innehåll (antal och typ). Se typlösning T09-101.
  > Mängd:
  > Typlösning: T09-101 beskriver hur genomföring med skyddsplåt utförts samt hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Inga gjutsår får finnas i anslutning till genomföringen.
  > Motgjuten isolering i vägg finns normalt endast i skyddsrum typ S7,
  > Askr, Nskr samt TB74. Risk finns för läckage förbi genomföringen om
  > isoleringsskivor är gjutna direkt mot karmen. Samtliga genomföringar
  > ska vara åtkomliga för kontroll.

  > 09l Alla lösa komponenter till genomföring
  > med skyddsplåt är förvarade i förrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 09l-1 Fel: Alla lösa komponenter är inte förvarade i skyddsrumsförrådet.
  > Åtgärd: Alla lösa komponenter till genomföring med
  > skyddsplåt lägges i gemensam förpackning och placeras i skyddsrumsförrådet. Förpackningen märks med
  > innehåll (antal och typ). Se typlösning T09-101.
  > Typlösning: T09-101 beskriver hur genomföring med skyddsplåt utförts samt hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Alla lösa komponenter till genomföring med skyddsplåt
  > eller skyddsplåt typ GSL ska förvaras i skyddsrumsförrådet. Här avses
  > eventuella plåtar, skruvar, muttrar, tätningslister och betongproppar
  > alternativt tegelstenar. I skyddsrum byggda mellan 1945-1968 består
  > skruvarna av fasta gängstänger som inte går att skruva loss. Skyddsplåt typ GSL får sitta uppe eller ligga i förrådet.

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

Källa för villkoret:

- **MCF0197:utrustning:vissa** – Exempel på utrustning och installationer som ska finnas i vissa skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 10

  > • Skyddsplåtar – för att sätta
  > igen ventilation som används
  > i fredstid.
  > • Monterbara pelare med fotplåtar
  > och fast nyckel – används om
  > infästningspunkter i tak finns.
  > • Frånluftskanal – finns om
  > toalettutrymme inte har gemensam vägg med fast luftsluss.
  > • Uteluftskanal – finns i olika
  > utföranden, inte alltid en kanal
  > som monteras utan kan vara
  > ingjuten.
  > • Splitterskyddsplåt till automatisk
  > övertrycksventil – gäller skyddsrum byggda från 1974 och framåt.
  > • Splitterskyddsplåt till skyddsrumsdörr – gäller skyddsrum
  > byggda från 1992 och framåt
  > och där skyddsrumsdörren
  > leder ut i det fria.
  > • Övertrycksmätare och genomföring för övertrycksmätare
  > – gäller främst skyddsrum
  > utrustade med FAG-filter.
  > • Antenn- och telegenomföring
  > – gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Avstängningsventiler ska
  > finnas på rörledningar
  > som går genom eller till
  > skyddsrummet.
  > • Slang med strålrör – gäller
  > skyddsrum byggda från 1974
  > och framåt.
  > • Elinstallation, gruppcentral
  > och kabelgenomföringar –
  > krav på egen gruppcentral
  > gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Fånganordningar till
  > belysningsarmaturer och
  > värmeelement – gäller
  > skyddsrum byggda från
  > 1961 och framåt samt om
  > modernisering skett.
  > • Ritning över hur skyddsrummet ska ställas i ordning
  > – gäller skyddsrum byggda
  > från 1978 och framåt.

## Fas 4: Övrig utrustning och el (`sr15.fas.ovrigt`)

### Steg 13. Montera de monterbara pelarna

- [ ] Granskad
- Id: `sr15.pelare`
- Gör först: Töm skyddsrummet på det som hör till fredsanvändningen (`sr15.tomning`)
- Villkor: Gäller när det finns infästningspunkter för pelare i taket. (källa: MCF0197:utrustning:vissa)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:11** – Monterbar pelare  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 113–117 (tryckta sidor 111–115)

  Utdrag, kontrollpunkt 11a, 11b (ordagrant):

  > 11a Antal pelare och fotplåtar är rätt. -|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 11a-1 Fel: Pelare saknas.
  > Åtgärd: Pelare enligt typlösning T11-101 ska anskaffas. Mängd:
  > 11a-2 Fel: Fotplåt saknas.
  > Åtgärd: Fotplåt enligt typlösning T11-101 ska anskaffas.
  > Mängd:
  > Typlösning: T11-101 beskriver hur monterbar pelare utförts samt hur
  > underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 11.1
  > Kommentar: Det ska finnas en fotplåt till varje pelare. Samtliga monterbara pelare ska förvaras i skyddsrumsförrådet. Om pelarna inte kan
  > förvaras i det befintliga skyddsrumsförrådet godtas det att pelarna inklusive fotplåtar förvaras i ett separat varmt, torrt och låst utrymme i
  > samma byggnad. Särskild skyltning om detta ska vara utfört i skyddsrumsförrådet. Även det separata utrymmet för pelarna ska vara skyltat. Pelare ska vara cirkulära med styrdubb i topp och montageskruv i
  > botten. Nya pelare ska vara certifierade.

  > 11b Pelare har rätt längd. -|2|3 Ja
  > Nej
  > A|- E Ej aktuell
  > 11b-1 Fel: För kort pelare.
  > Åtgärd: Pelare ska förlängas enligt typlösning
  > T11-102.
  > Mängd:
  > 11b-2 Fel: För lång pelare.
  > Åtgärd: Pelare ska kortas enligt typlösning
  > T11-103.
  > Mängd:
  > Typlösning: T11-102 beskriver hur en för kort monterbar pelare ska
  > åtgärdas. T11-103 beskriver hur en för lång monterbar pelare ska
  > åtgärdas.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 11.1
  > Kommentar: Längden på samtliga pelare ska kontrolleras. Kontroll
  > sker genom mätning. Pelarens längd ska vara rumshöjden minus 140
  > mm. Endast vid tveksamma fall ska provmontering ske. Kontrollera om
  > rumshöjden varierar. Om rumshöjden är lika ska samtliga pelare ha
  > samma längd. Vid olika rumshöjder och pelarlängder ska anvisning
  > ges var de olika pelarna ska placeras. Nya pelare ska vara certifierade.

Källa för villkoret:

- **MCF0197:utrustning:vissa** – Exempel på utrustning och installationer som ska finnas i vissa skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 10

  > • Skyddsplåtar – för att sätta
  > igen ventilation som används
  > i fredstid.
  > • Monterbara pelare med fotplåtar
  > och fast nyckel – används om
  > infästningspunkter i tak finns.
  > • Frånluftskanal – finns om
  > toalettutrymme inte har gemensam vägg med fast luftsluss.
  > • Uteluftskanal – finns i olika
  > utföranden, inte alltid en kanal
  > som monteras utan kan vara
  > ingjuten.
  > • Splitterskyddsplåt till automatisk
  > övertrycksventil – gäller skyddsrum byggda från 1974 och framåt.
  > • Splitterskyddsplåt till skyddsrumsdörr – gäller skyddsrum
  > byggda från 1992 och framåt
  > och där skyddsrumsdörren
  > leder ut i det fria.
  > • Övertrycksmätare och genomföring för övertrycksmätare
  > – gäller främst skyddsrum
  > utrustade med FAG-filter.
  > • Antenn- och telegenomföring
  > – gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Avstängningsventiler ska
  > finnas på rörledningar
  > som går genom eller till
  > skyddsrummet.
  > • Slang med strålrör – gäller
  > skyddsrum byggda från 1974
  > och framåt.
  > • Elinstallation, gruppcentral
  > och kabelgenomföringar –
  > krav på egen gruppcentral
  > gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Fånganordningar till
  > belysningsarmaturer och
  > värmeelement – gäller
  > skyddsrum byggda från
  > 1961 och framåt samt om
  > modernisering skett.
  > • Ritning över hur skyddsrummet ska ställas i ordning
  > – gäller skyddsrum byggda
  > från 1978 och framåt.

### Steg 14. Montera övrig utrustning enligt dess instruktioner

- [ ] Granskad
- Id: `sr15.ovrig-utrustning`
- Gör först: –
- Villkor: Vilken utrustning som finns skiljer sig mellan skyddsrum. (källa: MCF0197:utrustning:alla, MCF0197:utrustning:vissa)

Källor:

- **MCF0197:iordningstallande:montera-utrustning** (primär källa) – Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera utrustning och komponenter som hör till skyddsrumsdriften enligt deras medföljande instruktioner.

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

Källa för villkoret:

- **MCF0197:utrustning:alla** – Exempel på utrustning och installationer som ska finnas i alla skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 9

  > • Luftsluss – fast eller monterbar.
  > • Skyddsrumsdörrar, eventuellt skjutbara väggelement, och gasdörrar.
  > • Tröskel – fast eller monterbar.
  > • Reservutgång, utförd antingen med
  > betongelement eller med stållucka.
  > • Ventilationsaggregat med tillbehör.
  > • Skyddsfilter – gas- och dimfilter,
  > sandfilter eller FAG-filter.
  > • Automatisk övertrycksventil
  > – i skyddsrum med fast
  > luftsluss finns även fast
  > övertrycksventil.
  > • Stötvågsventil – en per
  > ventilationsaggregat, gäller
  > endast skyddsrum med gas- och dimfilter eller FAG-filter.
  > • Tilluftskanaler.
  > • Uppvärmningsanordning.
  > • Belysning.
  > • Tätningslister till dörrar,
  > eventuella luckor och
  > skyddsplåtar.
  > • Tappställe för vatten,
  > golvbrunn och eventuell
  > ventilgrop samt nyckel till
  > avstängningsbar golvbrunn
  > – finns inte i alla skyddsrum
  > byggda före 1961.
  > • Toalettutrymmen, toalett- och vattenkärl.
  > • Verktyg för demontering av
  > fredsinredning, iordningställande och evakuering.
  > • Monteringsanvisningar samt
  > drifts- och skötselinstruktioner.

- **MCF0197:utrustning:vissa** – Exempel på utrustning och installationer som ska finnas i vissa skyddsrum:  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 10

  > • Skyddsplåtar – för att sätta
  > igen ventilation som används
  > i fredstid.
  > • Monterbara pelare med fotplåtar
  > och fast nyckel – används om
  > infästningspunkter i tak finns.
  > • Frånluftskanal – finns om
  > toalettutrymme inte har gemensam vägg med fast luftsluss.
  > • Uteluftskanal – finns i olika
  > utföranden, inte alltid en kanal
  > som monteras utan kan vara
  > ingjuten.
  > • Splitterskyddsplåt till automatisk
  > övertrycksventil – gäller skyddsrum byggda från 1974 och framåt.
  > • Splitterskyddsplåt till skyddsrumsdörr – gäller skyddsrum
  > byggda från 1992 och framåt
  > och där skyddsrumsdörren
  > leder ut i det fria.
  > • Övertrycksmätare och genomföring för övertrycksmätare
  > – gäller främst skyddsrum
  > utrustade med FAG-filter.
  > • Antenn- och telegenomföring
  > – gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Avstängningsventiler ska
  > finnas på rörledningar
  > som går genom eller till
  > skyddsrummet.
  > • Slang med strålrör – gäller
  > skyddsrum byggda från 1974
  > och framåt.
  > • Elinstallation, gruppcentral
  > och kabelgenomföringar –
  > krav på egen gruppcentral
  > gäller skyddsrum byggda
  > från 1961 och framåt.
  > • Fånganordningar till
  > belysningsarmaturer och
  > värmeelement – gäller
  > skyddsrum byggda från
  > 1961 och framåt samt om
  > modernisering skett.
  > • Ritning över hur skyddsrummet ska ställas i ordning
  > – gäller skyddsrum byggda
  > från 1978 och framåt.

### Steg 15. Koppla bort elcentralen för fredsbruk

- [ ] Granskad
- Id: `sr15.elcentral`
- Gör först: –
- Villkor: Gäller när det finns en elcentral för fredsbruk. (källa: MCF0197:iordningstallande:elcentral)

Källor:

- **MCF0197:iordningstallande:elcentral** (primär källa) – Koppla bort elcentral för fredsbruk om sådan finns.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Koppla bort elcentral för fredsbruk om sådan finns.

- **SR15:7:31** – Ledningar och centraler  
  Skyddsrum SR 15 – Handbok, PDF-sidor 102–103

  > Enligt författningskraven i kapitel 2 ska det i skyddsrummet finnas ett antal funktioner
  > som försörjs med elektricitet. Elinstallationerna ska via en gruppcentral vara anslutna
  > direkt till byggnadens huvudcentral. Genomföring i skyddsrummets stomme ska
  > uppfylla kraven på tålighet. Skyddsrummet ska skyltas på ett sådant sätt att tydlig
  > information för iordningställandet och driften erhålls. Detta uppfylls med följande
  > utförande.
  > Det ska finnas en gruppcentral utrustad med skydd mot jordfel
  > inne i skyddsrummet. Denna ska endast betjäna funktioner som
  > hör till skyddsrummet och får inte placeras i luftslussen. Elinstallationer ska fördelas på skilda gruppsäkringar eller personsäkerhetsbrytare så att jordfel inte kan slå ut alla förbrukare i skyddsrummet.
  > Detta innebär att eluttagen fördelas i minst två grupper, det samma
  > gäller för skyddsrumsbelysningen. Om skyddsrummet är utrustat
  > med två fläktaggregat så ska dessa inte ligga i samma grupp.
  > Samling av olika förbrukartyper i samma grupp är tillåtet.
  > Huvudledningen till skyddsrummet ska vara ansluten till särskilda
  > säkringar i byggnadens eller byggnadsdelens huvudcentral. Vid
  > passage genom skyddsrummets stomme ska täta genomföringar
  > och ledningar som kan förslutas i sådana användas. Genomföringarna ska vara certifierade för ändamålet enligt 8:12.
  > Vid den huvudcentral som betjänar skyddsrummet ska det anges
  > på gruppschema eller skylt vilket skyddsrum som avses. Skyddsrummets gruppcentral ska vara försedd med ett gruppschema, där
  > det i klartext anges var huvudcentralen är placerad.
  > Elinstallationer får vara utförda såväl utanpåliggande som infällda.
  > Dock godtas inte utanpåliggande ledningar på anslutningsytor
  > mellan monterbar luftsluss och stomme. Rör för elledning får
  > gjutas in i skyddsrummets stomme om de förläggs mellan
  > konstruktionens ytter- och innerarmering. Ingjutning ska utföras
  > enligt 6:44 och infästning av elinstallationer enligt 6:26.
  > Fasta elinstallationer får inte finnas på konstruktioner som ska tas
  > bort vid skyddsrummets iordningställande. Undantag från detta får
  > göras för redan utförda installationer i befintliga skyddsrum under
  > förutsättning att demontering kan ske på ett säkert sätt av personer
  > utan fackkunskap.

- **SK16:4:14:21** – Elinstallationer  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 147–153 (tryckta sidor 145–151)

  Utdrag, kontrollpunkt 21a, 21c (ordagrant):

  > 21a Skyddsrummet har en egen gruppcentral. -|2|3 Ja
  > Nej
  > A|- E Ej aktuell
  > 21a-1 Fel: Skyddsrummet saknar egen gruppcentral.
  > Åtgärd: Ny gruppcentral ska anordnas i skyddsrummet.
  > Se typlösning T21-101.
  > Typlösning: T21-101 beskriver hur elinstallationer i skyddsrum får
  > utföras samt hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Detta krav gäller generellt för dessa typer av skyddsrum.
  > Elcentralen sitter oftast inuti skyddsrummet men kan även sitta omedelbart utanför, vilket godtas. Ny gruppcentral ska placeras i skyddsrummet. Gruppcentral får ej ersättas med avsäkring i huvudcentralen.
  > För skyddsrum byggda enligt TB78 får två skyddsrum med intern dörr
  > emellan utföras med endast en gruppcentral.

  > 21c Säkerhetsbrytare finns för installation
  > som ska demonteras.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 21c-1 Fel: Säkerhetsbrytare saknas för installation som ska
  > demonteras.
  > Åtgärd: Installation som ska demonteras ska kompletteras med säkerhetsbrytare enligt typlösning T21-102.
  > Typlösning: T21-102 beskriver hur saknad säkerhetsbrytare för
  > fredsinstallation ska anordnas.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Vid säkerhetsbrytaren ska det finnas anvisning om hur
  > denna låses i frånslaget läge. Installationer som ska demonteras kan
  > t.ex. utgöras av maskiner eller installationer i lätta mellanväggar. För
  > att dessa ska kunna tas bort på ett säkert sätt krävs säkerhetsbrytare.
  > Detta ska framgå av iordningställanderitningen.

Källa för villkoret:

- **MCF0197:iordningstallande:elcentral** – Koppla bort elcentral för fredsbruk om sådan finns.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Koppla bort elcentral för fredsbruk om sådan finns.

## Fas 5: Vatten och toalett (`sr15.fas.vatten`)

#### Notering `sr15.not.avbrott`: Var beredd på avbrott i vatten, el och värme.

- [ ] Granskad
- Notering, inget steg: ingen bock och räknas inte som framsteg.

- **MCF0197:iordningstallande:avbrott** (primär källa) – I en krigssituation får du vara beredd på att det kan vara avbrott i exempelvis vatten-, el- och värmeförsörjningen till skyddsrummet.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 15

  > I en krigssituation får du vara beredd på att det kan vara avbrott i
  > exempelvis vatten-, el- och värmeförsörjningen till skyddsrummet.

### Steg 16. Fyll vattenkärlen

- [ ] Granskad
- Id: `sr15.vattenkarl`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:vattenkarl** (primär källa) – Fyll upp vattenkärlen.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Fyll upp vattenkärlen.

- **SR15:7:41** – Grundutrustning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 105–107

  > Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning som behövs
  > för att det ska kunna ställas i ordning för sitt ändamål. Det ska också finnas toaletter
  > samt utrustning för att förvara vatten i skyddsrummet. Detta uppfylls med följande
  > utförande.
  > Skyddsrummet ska förses med en grundutrustning enligt
  > tabell 7:41a. Omfattningen av viss utrustning är beroende av hur
  > skyddsrummet utformas. Om det har en så komplicerad fredsinredning att denna inte kan demonteras med grundutrustningen,
  > ska det förses med den ytterligare utrustning som behövs.
  > Varje toalettutrymme enligt 7:14 ska förses med tre stapelbara
  > toalettkärl med förslutbara lock och en passande sittring med lock.
  > Volymen för ett enskilt kärl ska vara minst 30 liter. Kärlen ska ha
  > en normal sitthöjd och vara utförda i ett åldringsbeständigt och
  > slagtåligt material som tål upprepad invändig och utvändig
  > vattenspolning.
  > För förvaring av vatten ska skyddsrummet förses med förslutbara
  > och stapelbara förvaringskärl med en sammanlagd volym av minst
  > 10 liter per skyddsplats, dock minst 300 liter. Kärlen ska vara
  > godkända för förvaring av livsmedel samt vara utförda i ett
  > åldringsbeständigt och slagtåligt material som tål upprepad invändig och utvändig vattenspolning. Volymen för ett enskilt kärl
  > ska vara minst 50 liter och högst 100 liter. Texten ”Vattenkärl” ska
  > genom beständig märkning finnas på kärlets utsida tillsammans
  > med uppgift om kärlets volym i liter.
  > Tabell 7:41a. Grundutrustning
  > Utrustning Utförande Mängd
  > Öppningstätning Fogmassa i patroner om 0,3 liter för varje igensättning med betongelement. Fogmassan ska
  > tillhöra klass 12,5P enligt SS-ISO 11600. Tillverkningsdatum och klasstillhörighet ska vara
  > angiven genom särskild märkning på förpackningen, vilken ska vara utförd så att den förblir tät.
  > 6 patroner
  > Dörrtätning Fogmassa i patroner om 0,3 liter för varje
  > skyddsrumsdörr. Pardörr räknas som två dörrar.
  > Kvalitet på fogmassan enligt ovan.
  > 1 patron
  > Fogspruta Passande till patroner om 0,3 liter. Tåligt
  > utförande.
  > 2 st
  > Spetsig grävspade Stålblad 210x360 1 st
  > Brytspett 7 kg. Enligt SMS 1591. 1 st
  > Bräckjärn Ca 750 mm. Tåligt utförande. 1 st
  > Bågfilsställning För 300 mm blad. Tåligt utförande. 1 st
  > Bågfilsblad 300 mm av snabbstål, 24 tänder per tum.
  > Enligt SS-ISO 2336-1.
  > 6 st
  > Flatmejsel Ca 150 mm. Tåligt utförande. 1 st
  > Spetsmejsel Ca 300 mm. Tåligt utförande. 1 st
  > Polygriptång 250 mm. Enligt SS-ISO 8976. 1 st
  > Mejselhammare 1,5 kg med skaft. Tåligt utförande. 1 st
  > Verkstadsslägga 4 kg med skaft. Tåligt utförande. 1 st
  > Lina 10 m, minst φ 6 mm, brottlast minst 5 kN 1 st
  > Skiftnyckel 375 mm. Enligt SS 3469. 2 st
  > Hink 12 liter 5 st
  > Pelarnyckel Fast nyckel passande till monterbar pelares fotskruv. (Endast då monterbar pelare finns)
  > 2 st
  > Dörrnyckel Fast nyckel med vidd 36 mm, passande till
  > skyddsrumsdörren
  > 1 st
  > Mittpostnyckel Fast nyckel med vidd 30 mm, passande till
  > skyddsrumsdörrens mittpost. (Endast då dörr med
  > mittpost finns)
  > 2 st
  > Golvbrunnsnyckel
  > Vattenslang
  > Elradiatorer 1)
  > Kärl
  > Ritning
  > Fast nyckel, passande till vald golvbrunn, en för
  > varje golvbrunn
  > 10 m längd i rulle med reglerbart munstycke och
  > passande förskruvning till tappstället
  > Ska kunna hålla skyddsrummet frostfritt när det är
  > tomt och vara manuellt reglerbara, fristående och
  > med stickproppsanslutning.
  > Utförande enligt 7:41
  > Utförande enligt 7:42
  > 1 st
  > 1 st
  > Beräknas
  > Beräknas
  > Anpassas
  > 1) Krävs om utrymmet inte har fast installerad och inne i skyddsrummet manuellt
  > reglerbar uppvärmningsanordning. Infästning enligt avsnitt 6:26.

- **SK16:4:14:19** – Tappställe och golvbrunn  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 144–145 (tryckta sidor 142–143)

  Utdrag, kontrollpunkt 19b (ordagrant):

  > 19b Tappställe är försett med slang och strålrör.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 19b-1 Fel: Slang och strålrör med passande förskruvning
  > saknas.
  > Åtgärd: Ny slang och strålrör med passande förskruvning ska anskaffas och provmonteras.
  > Se typlösning T19-101.
  > Typlösning: T19-101 beskriver hur tappställe och golvbrunn i skyddsrum för ut-förts samt hur underhåll av ingående komponenter ska
  > ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Krav på slang och strålrör gäller från och med TB 74.

### Steg 17. Stäng ventilen i golvbrunnen eller ventilgropen

- [ ] Granskad
- Id: `sr15.golvbrunn`
- Gör först: –

Källor:

- **MCF0197:iordningstallande:golvbrunn** (primär källa) – Stäng ventil i golvbrunn eller ventilgrop.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Stäng ventil i golvbrunn eller ventilgrop.

- **SR15:7:22** – Tappställe och avlopp  
  Skyddsrum SR 15 – Handbok, PDF-sidor 101–102

  > Enligt författningskraven i kapitel 2 ska skyddsrummet förses med tappställe och
  > avlopp. Detta uppfylls med följande utförande.
  > Minst ett tappställe för vatten ska finnas i skyddsrummet. Placeringen är valfri, men varje tappställe ska vara placerat ihop med en
  > golvbrunn. Tappställe får inte placeras i luftsluss.
  > Rörinstallationen ska utföras enligt 7:21. Ett tappställe ska förses
  > med utrustning enligt 7:41.
  > Skyddsrummet ska ha ett avlopp anslutet till ett näraliggande
  > avloppsnät. Om detta inte är möjligt får avloppet ledas till en
  > samlingsbrunn belägen omedelbart utanför skyddsrummet. Denna
  > samlingsbrunn ska kunna ta emot en vätskemängd om minst
  > 0,5 m3
  > från varje skyddsrum som den betjänar.
  > Avloppet ska förses med minst en golvbrunn i skyddsrummets
  > golv. Varje golvbrunn ska vara manuellt stängbar och stängningsanordningen ska sitta i golvbrunnen. Golvbrunn utan egen
  > avstängningsanordning eller med automatisk avstängningsanordning godtas inte. Alla golvbrunnar i skyddsrummet ska vara
  > certifierade för ändamålet enligt 8:12.
  > Avlopp utan golvbrunn avsedd för fredsbruk ska förses med en
  > konstruktion i den omslutande stommen som permanent stänger
  > avloppet vid skyddsrumsdrift. Utförande enligt typlösning utgiven
  > av MSB godtas.
  > Genomgående avloppsledningar inne i skyddsrummet utan anslutna avloppsenheter inom skyddsrummet ska utföras i rostfritt
  > stålrör som minst klarar tryckklass PN 10. Röret får förses med
  > skarvar om dessa utförs minst lika tåliga som röret. Samma sak
  > gäller renslucka och s.k. råttstopp. Genomföringar i skyddsrummets stomme ska utföras som separata konstruktioner, vilka
  > ska vara certifierade för ändamålet enligt 8:12.

- **SK16:4:14:19** – Tappställe och golvbrunn  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 144–145 (tryckta sidor 142–143)

  Utdrag, kontrollpunkt 19c, 19e (ordagrant):

  > 19c Golvbrunn för skyddsrumsdrift är avstängningsbar.
  > 1|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 19c-1 Fel: Avstängningsanordning saknas i golvbrunn.
  > Åtgärd: Ny golvbrunn enligt typlösning T18-105 ska
  > anordnas.
  > Mängd:
  > 19c-2 Fel: Avstängningsanordning i golvbrunn fungerar ej.
  > Åtgärd: Avstängningsanordning ska sättas i funktion
  > eller bytas ut. Se typlösning T19-101.
  > Mängd:
  > Typlösning: T18-105 beskriver hur ny golvbrunn i befintligt skyddsrum ska an-ordnas. T19-101 beskriver hur tappställe och golvbrunn i
  > skyddsrum för ut-förts samt hur underhåll av ingående komponenter
  > ska ske.
  > Kontroll: Kvalificerad skyddsrumssakkunnig (T18-105). Dokumenterad
  > egenkontroll (T19-101).
  > Illustration: -
  > Kommentar: I skyddsrum typ 1 saknas ibland golvbrunn, vilket var
  > tillåtet. Golvbrunn för skyddsrumsdrift ska alltid vara avstängningsbar.
  > Golvbrunn med automatisk stängningsanordning, oftast i form av en
  > gummiboll, förekommer. Om bollen är defekt eller saknas ska ny boll
  > monteras. Stängningsanordning i golvbrunn ska alltid vara monterad.
  > Förutom golvbrunn för skyddsrumsdrift kan det förekomma golvbrunnar avsedda för fredsbruk, som saknar egen avstängning och i stället
  > är anslutna till ventilgrop. Förkommen eller ej fungerande avstängningsanordning är en U-åtgärd. Åtgärden vid golvbrunn som saknar
  > avstängningsanordning är en E-åtgärd.

  > 19e Nyckel till golvbrunn finns och är förvarad
  > i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 19e-1 Fel: Nyckel till golvbrunn saknas.
  > Åtgärd: Nyckel till golvbrunn införskaffas och
  > placeras i skyddsrumsförrådet. Se typlösning T19-101.
  > Mängd:
  > 19e-2 Fel: Nyckel till golvbrunn är ej förvarad i skyddsrumsförrådet.
  > Åtgärd: Nyckel till golvbrunn demonteras och
  > placeras i skyddsrumsförrådet. Se typlösning T19-101.
  > Mängd:
  > Typlösning: T19-101 beskriver hur tappställe och golvbrunn i skyddsrum för ut-förts samt hur underhåll av ingående komponenter ska
  > ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Sitter nyckel uppsatt ska nyckel demonteras och placeras
  > i förrådet. Tillhörande väggmontage samt skylt demonteras.

- **SK16:4:14:18** – Avloppsinstallationer  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 140–143 (tryckta sidor 138–141)

  Utdrag, kontrollpunkt 18f (ordagrant):

  > 18f Ventilgrop har fungerande avstängningsventil.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 18f-1 Fel: Avstängningsventil fungerar ej.
  > Åtgärd: Avstängningsventil ska ersättas med ny avstängningsventil. Se typlösning T18-101.
  > Mängd:
  > 18f-2 Fel: Avstängningsventil kärvar.
  > Åtgärd: Avstängningsventil ska rengöras och smörjas.
  > Se typlösning T18-101.
  > Typlösning: T18-101 beskriver hur avloppsinstallationer i skyddsrum
  > för freds-användning utförts samt hur underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 18.2
  > Kommentar: Ventilgrop kan finnas såväl inuti som utanför skyddsrummet.

### Steg 18. Montera toalettutrymmena och ställ in toalettkärlen

- [ ] Granskad
- Id: `sr15.toalettutrymmen`
- Gör först: Töm skyddsrummet på det som hör till fredsanvändningen (`sr15.tomning`)

Källor:

- **MCF0197:iordningstallande:toalettutrymmen** (primär källa) – Montera upp toalettutrymmen och ställ in toalettkärlen på respektive plats.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Montera upp toalettutrymmen och ställ in toalettkärlen
  > på respektive plats.

- **SR15:7:14** – Frånluft  
  Skyddsrum SR 15 – Handbok, PDF-sidor 98–100

  > Enligt författningskraven i kapitel 2 ska det finnas toaletter i skyddsrummet. Frånluften ska borttransporteras från skyddsrummet via toalettutrymmena och via en
  > luftsluss. Detta uppfylls med följande utförande.
  > Delsystemet för frånluft utgörs av
  > • torrklosetter
  > • luftsluss
  > • frånluftskanal
  > • genomföring genom stommen
  > • övertrycksventil
  > • splitterskydd
  > Skyddsrummet ska förses med ett utrymme för torrklosett för varje
  > påbörjat 30-tal skyddsplatser, dock minst två utrymmen. Varje
  > utrymme ska anordnas separat genom en för utrymmet samman
  > hållande stomme, där avskärmning är utförd åt alla håll och utgör
  > en sammanhållen del av utrymmets stomme. Insläpp för luft ska
  > anordnas vid golvet. Vid flera utrymmen ska dessa kunna anslutas
  > till varandra. Utförande enligt typlösning utgiven av MSB godtas.
  > Infästning ska utföras enligt 6:26.
  > Skyddsrummet ska förses med en luftsluss med en inre area om
  > minst 1,2 m2
  > . Den ska anslutas mot dörr som räknas som
  > inrymningsväg. Luftslussen ska vara utformad så att normal
  > passering inte hindras då slussning inte krävs. Om den maximala
  > arean enligt 5:22 inte överskrids ska luftslussen vara monterbar
  > och utförd i plåt eller liknande styvt material. I övriga fall ska den
  > vara fast och utförd i armerad betong. Monterbar luftsluss får inte
  > anslutas mot pardörr.
  > Mellan toalettutrymmenas överdel och luftslussen ska det anordnas en frånluftskanal. Denna ska anslutas så att det finns en
  > frånluftsöppning till varje toalettutrymme. Frånluftskanalen ska ha
  > en diameter på 160 mm. Den ska genom ett anslutningsdon
  > anslutas till luftslussen vid slussens ena sida. Luftinsläpp ska även
  > vara möjligt genom den motstående sidan i luftslussen. Utförande
  > enligt typlösning utgiven av MSB godtas.
  > Vid placering av monterbar luftsluss ska avståndet från vägghörn
  > vara tillräckligt stort för att medge montering. Anslutningsytorna
  > mellan luftslussen och väggen ska vara släta och fria från elkablar,
  > rör och dylikt.
  > I luftslussens yttervägg, dvs. skyddsrummets omslutande stomme,
  > ska det finnas genomföringar för frånluft motsvarande varje ventilationsaggregats kapacitet. Varje genomföring ska vara försedd
  > med en övertrycksventil, vilken ska placeras på motstående sida
  > till frånluftskanal så att diagonalt luftflöde genom slussen möjliggörs. Ventilens nominella luftflöde ska vara minst 300 m3
  > /h vid ett
  > högsta tryckfall av 200 Pa. Ventilerna ska placeras i nedre delen
  > av luftslussen med ett minsta inbördes centrumavstånd av 300 mm
  > och med centrum minst 600 mm över golv. Genomföringen ska
  > vara försedd med ett splitterskydd på utsidan av stommen.
  > Luftslussen, övertrycksventilen, genomföringen och splitterskyddet ska vara certifierade för ändamålet enligt 8:12. Infästning ska
  > utföras enligt 6:26.

- **SR15:7:41** – Grundutrustning  
  Skyddsrum SR 15 – Handbok, PDF-sidor 105–107

  > Enligt författningskraven i kapitel 2 ska skyddsrummet ha den utrustning som behövs
  > för att det ska kunna ställas i ordning för sitt ändamål. Det ska också finnas toaletter
  > samt utrustning för att förvara vatten i skyddsrummet. Detta uppfylls med följande
  > utförande.
  > Skyddsrummet ska förses med en grundutrustning enligt
  > tabell 7:41a. Omfattningen av viss utrustning är beroende av hur
  > skyddsrummet utformas. Om det har en så komplicerad fredsinredning att denna inte kan demonteras med grundutrustningen,
  > ska det förses med den ytterligare utrustning som behövs.
  > Varje toalettutrymme enligt 7:14 ska förses med tre stapelbara
  > toalettkärl med förslutbara lock och en passande sittring med lock.
  > Volymen för ett enskilt kärl ska vara minst 30 liter. Kärlen ska ha
  > en normal sitthöjd och vara utförda i ett åldringsbeständigt och
  > slagtåligt material som tål upprepad invändig och utvändig
  > vattenspolning.
  > För förvaring av vatten ska skyddsrummet förses med förslutbara
  > och stapelbara förvaringskärl med en sammanlagd volym av minst
  > 10 liter per skyddsplats, dock minst 300 liter. Kärlen ska vara
  > godkända för förvaring av livsmedel samt vara utförda i ett
  > åldringsbeständigt och slagtåligt material som tål upprepad invändig och utvändig vattenspolning. Volymen för ett enskilt kärl
  > ska vara minst 50 liter och högst 100 liter. Texten ”Vattenkärl” ska
  > genom beständig märkning finnas på kärlets utsida tillsammans
  > med uppgift om kärlets volym i liter.
  > Tabell 7:41a. Grundutrustning
  > Utrustning Utförande Mängd
  > Öppningstätning Fogmassa i patroner om 0,3 liter för varje igensättning med betongelement. Fogmassan ska
  > tillhöra klass 12,5P enligt SS-ISO 11600. Tillverkningsdatum och klasstillhörighet ska vara
  > angiven genom särskild märkning på förpackningen, vilken ska vara utförd så att den förblir tät.
  > 6 patroner
  > Dörrtätning Fogmassa i patroner om 0,3 liter för varje
  > skyddsrumsdörr. Pardörr räknas som två dörrar.
  > Kvalitet på fogmassan enligt ovan.
  > 1 patron
  > Fogspruta Passande till patroner om 0,3 liter. Tåligt
  > utförande.
  > 2 st
  > Spetsig grävspade Stålblad 210x360 1 st
  > Brytspett 7 kg. Enligt SMS 1591. 1 st
  > Bräckjärn Ca 750 mm. Tåligt utförande. 1 st
  > Bågfilsställning För 300 mm blad. Tåligt utförande. 1 st
  > Bågfilsblad 300 mm av snabbstål, 24 tänder per tum.
  > Enligt SS-ISO 2336-1.
  > 6 st
  > Flatmejsel Ca 150 mm. Tåligt utförande. 1 st
  > Spetsmejsel Ca 300 mm. Tåligt utförande. 1 st
  > Polygriptång 250 mm. Enligt SS-ISO 8976. 1 st
  > Mejselhammare 1,5 kg med skaft. Tåligt utförande. 1 st
  > Verkstadsslägga 4 kg med skaft. Tåligt utförande. 1 st
  > Lina 10 m, minst φ 6 mm, brottlast minst 5 kN 1 st
  > Skiftnyckel 375 mm. Enligt SS 3469. 2 st
  > Hink 12 liter 5 st
  > Pelarnyckel Fast nyckel passande till monterbar pelares fotskruv. (Endast då monterbar pelare finns)
  > 2 st
  > Dörrnyckel Fast nyckel med vidd 36 mm, passande till
  > skyddsrumsdörren
  > 1 st
  > Mittpostnyckel Fast nyckel med vidd 30 mm, passande till
  > skyddsrumsdörrens mittpost. (Endast då dörr med
  > mittpost finns)
  > 2 st
  > Golvbrunnsnyckel
  > Vattenslang
  > Elradiatorer 1)
  > Kärl
  > Ritning
  > Fast nyckel, passande till vald golvbrunn, en för
  > varje golvbrunn
  > 10 m längd i rulle med reglerbart munstycke och
  > passande förskruvning till tappstället
  > Ska kunna hålla skyddsrummet frostfritt när det är
  > tomt och vara manuellt reglerbara, fristående och
  > med stickproppsanslutning.
  > Utförande enligt 7:41
  > Utförande enligt 7:42
  > 1 st
  > 1 st
  > Beräknas
  > Beräknas
  > Anpassas
  > 1) Krävs om utrymmet inte har fast installerad och inne i skyddsrummet manuellt
  > reglerbar uppvärmningsanordning. Infästning enligt avsnitt 6:26.

- **SK16:4:14:16** – Toalettutrymme  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 133–135 (tryckta sidor 131–133)

  Utdrag, kontrollpunkt 16b, 16c (ordagrant):

  > 16b Toalettutrymmen är kompletta. 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 16b-1 Fel: Skärmvägg och dörr till toalettutrymme saknas.
  > Åtgärd: Nytt toalettutrymme ska anskaffas bestående
  > av skärmväggar med dörr eller väggkonsoler med
  > plastväv. I senare fallet ska infästning i vägg göras
  > enligt tillverkarens anvisningar. Lägges i förrådet efter
  > provmontering. Se typlösning T16-101.
  > Mängd:
  > 16b-2 Fel: Plastväv till toalettutrymme saknas.
  > Åtgärd: Ny plastväv ska anskaffas. Se typlösning
  > T16-101.
  > Mängd:
  > 16b-3 Fel: Konsol till toalettutrymme av plastväv saknas.
  > Åtgärd: Ny konsol ska anskaffas. Se typlösning
  > T16-101.
  > Mängd:
  > 16b-4 Fel: Infästning till toalettutrymme av plastväv saknas.
  > Åtgärd: Ny infästning ska anordnas enligt monteringsanvisningen. Se typlösning T16-101.
  > Mängd:
  > 16b-5 Fel: Monteringsanvisning till toalettutrymme av plastväv
  > saknas.
  > Åtgärd: Ny monteringsanvisning ska anskaffas.
  > Se typlösning T16-101.
  > Mängd:
  > Typlösning: T16-101 beskriver hur toalettutrymme utförts samt hur
  > underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Saknas både plastvägg och konsoler ska nya kompletta
  > utrymmen anskaffas.

  > 16c Toalettkärl är kompletta. 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 16c-1 Fel: Toalettkärl saknas eller är defekta.
  > Åtgärd: Nya godkända plastkärl med lock ska anskaffas. Se typlösning T16-101.
  > Mängd:
  > 16c-2 Fel: Plastsäckar till toalettkärl av papp saknas.
  > Åtgärd: Nya godkända plastkärl med lock ska anskaffas. Se typlösning T16-101.
  > Mängd:
  > 16c-3 Fel: Sittring till toalettkärl saknas.
  > Åtgärd: Ny sittring ska anskaffas. Se typlösning
  > T16-101.
  > Mängd:
  > 16c-4 Fel: Lock till toalettkärl av plast saknas.
  > Åtgärd: Nytt lock ska anskaffas. Se typlösning
  > T16-101.
  > Mängd:
  > Typlösning: T16-101 beskriver hur toalettutrymme utförts samt hur
  > underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Om toalettkärl eller plastsäckar saknas ska toalettkärl av
  > ny typ anskaffas. För varje defekt toalettkärl/plastsäckar ska tre nya
  > anskaffas. Om lock saknas ska nya lock anskaffas.

## Medvetna beslut

### Inget steg för att montera övertrycksventiler

- [ ] Granskad
- Id: `beslut.overtrycksventiler`

Punkten "Montera utrustning …" delas upp i flera steg, men inte i ett steg för övertrycksventilerna. SK 16 räknar "monterade övertrycksventiler" till den utrustning som ska vara monterad (25a), i skyddsrum typ 3 sitter de i luftslussen (05o), delarna mellan genomföring och ventil kan vara demonterade och förvaras då i förrådet (05f), och enligt SR 15 7:14 sitter de i genomföringar i luftslussens yttervägg. Ingen källa säger att de monteras vid iordningställandet, så ett sådant steg skulle lägga till ett krav. Noteringen om täthet (sr15.not.tathet) nämner att ventilerna öppnas vid övertryck.

Källor:

- **SK16:4:14:25** – Utrustning i skyddsrumsförrådet  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 168–170 (tryckta sidor 166–168)

  Utdrag, kontrollpunkt 25a (ordagrant):

  > 25a All lös utrustning är förvarad i skyddsrumsförrådet.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 25a-1 Fel: All lös utrustning är inte förvarad i skyddsrumsförrådet.
  > Åtgärd: Följande utrustning, befintlig eller anskaffad,
  > ska placeras i skyddsrumsförrådet. Se typlösning
  > T25-101.
  > Typlösning: T025-101 beskriver vilken utrustning som ska förvaras i
  > skydds-rumsförrådet.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar:
  > 1. Allmänt: All skyddsrumsutrustning som inte är monterad ska
  > alltid ligga i skyddsrumsförrådet. I skyddsrumsförrådet ska
  > även pelarna förvaras. I undantagsfall får ett underförråd till
  > skyddsrummet anordnas, i vilket endast pelare inklusive fotplåtar samt mittstolpe till pardörr/dubbeldörr förvaras. Anordnas underförråd ska skylt om detta uppsättas i skyddsrumsförrådet. Även underförrådet ska vara skyltat.
  > Med lös utrustning menas all utrustning som inte ska vara
  > monterad. Med monterad utrustning avses skyddsdörrar, som
  > alltid ska vara monterade, tätningslister till skyddsdörrar t.o.m.
  > 1992, gastäta dörrar, skyddsluckor, gastät lucka exklusive
  > handtag, fogade betongelement på in- och utsida samt motfyllda betongelement i skyddsrum typ 2, skjutbara väggelement, monterade fasta fläktar i skyddsrum typ 1 och 2, monterade stötvågsventiler, monterade övertrycksventiler samt
  > monterade uteluftskanaler. Allt övrigt ska förvaras i skyddsrumsförrådet. Här avses även t.ex. handtag och tätningslist till
  > gastät lucka, alla typer av intäckningar till skyddsplåt inklusive
  > gummilister och skruvar/muttrar, fläktar till skyddsrum typ 3,
  > tilluftskanaler, skyddsfilter, pelare samt skärmväggar till toaletter. Notera att alla skyddsplåtar inklusive skruvar och muttrar ska förvaras i skyddsrumsförrådet.
  > Beträffande filter gäller att i skyddsrum typ S7 och Askr rena-
  > des luften med hjälp av speciella gas- och dimfilter. Till varje
  > fläkt skulle minst två styck av varje filter finnas. Denna typ av
  > luftrening är inte längre godkänd. Detta innebär att finns gas- och dimfilter ska dessa bytas till kolfilter typ FAG. De gamla
  > filtren får inte sparas utan ska destrueras. Med FAG-filter menas ett filter bestående av ett förfilter, ett areosolfilter samt ett
  > gasfilter. Skyddsrum typ Nskr samt delvis TB74 hade sandfilter. Med sandfilter menas att frisk luft tas in utifrån, får passera genom ett utrymme med sand, beläget utvändigt eller invändigt, det s.k. sandfiltret, varefter luften tas in i skyddsrummet till tilluftsaggregatet varefter den fördelas i skyddsrummet.
  > Även dessa filter ska bytas till kolfilter typ FAG.
  > För skyddsrum typ 1 finns utrustningen ofta samlad i ett eller
  > flera fasta toalettutrymmen i skyddsrummet. Det förekommer
  > ofta att lös utrustning är staplad i varandra eller lagras i
  > varandra. Ofta ligger t.ex. övertrycksmätare, plastsäckar och
  > verktyg instoppade i TC eller vattenkärl. Alternativt ligger ofta
  > TC i vattenkärl. Tätningslister ligger ofta staplade i en hink
  > eller dylikt. Vattenkärl av papp ligger ofta staplade tre och tre.
  > I äldre skyddsrum finns ibland bårar, klädkrokar eller ficklampor. Dessa behövs inte längre utan ska kastas.
  > 2. Toalettutrymmen: Är antalet toalettutrymmen beräknat per påbörjat 25-tal platser ska detta inte betraktas som fel. Andra beräkningsgrunder har tidigare förekommit. Toalettutrymmen
  > kan bestå av fasta utrymmen, oftast byggda i trä, demonterbara utrymmen oftast byggda av träfiberskivor samt demonterbara toalettutrymmen bestående av stålkonsoler och plastduk. Skärmar av träfiberskivor kan ofta återfinnas i andra utrymmen än skyddsrummet. Dessa ska alltid vara placerade i
  > skyddsrumsförrådet. Om toalettkärl är defekta eller plastsäckar saknas, ska alltid nya kärl enligt SR anskaffas som ersättning. Observera att toalettkärl ibland ligger staplade inuti
  > vattenkärlen tillsammans med andra vattenkärl.
  > 3. Vattenkärl: Om vattenkärl är defekta eller plastsäckar saknas,
  > ska alltid nya kärl enligt SR anskaffas som ersättning.
  > Vattentunnor är ofta staplade inuti varandra. Vattentunnor av
  > papp staplade i varandra har oftast storleken 135, 100 respektive 65 liter. Observera att vattenkärl av papp ofta ligger
  > staplade i varandra. Ofta finns även toalettkärl staplade i
  > vattentunnorna.
  > 4. Verktyg: Saknas grundutrustning ska ny utrustning enligt SR
  > anskaffas. Förutom grundutrustning ska sådan utrustning
  > finnas som särskilt behövs för iordningställande av aktuellt
  > skyddsrum. Plomberad verktygslåda med certifieringsnummer
  > och utanpåsittande innehållsförteckning behöver ej brytas för
  > kontroll. I övrigt ska verktygslådor öppnas och kontrolleras.
  > Saknas fogmassa ska ny fogmassa inklusive fogsprutor enligt
  > SR anskaffas. Fogmassa ska vara i patroner. SR:s krav innebär mindre mängd fogmassa än tidigare regler och det godtas
  > att detta tillämpas generellt. Även skyddsrum av typ 1 ska
  > vara försedda med utrustning, trots att detta inte framgår av
  > de ursprungliga bestämmelserna. Dessa skyddsrum utrustades i efterhand genom en bestämmelse 1961 om att dessa
  > skyddsrum skulle förses med den utrustning som gällde för
  > Nskr-skyddsrum. För skyddsrum typ 3 ska förutom grundutrustningen dessutom finnas ytterligare en fogspruta (totalt 2
  > st), polygriptång, skiftnyckel med längd 375 mm (totalt 2 st),
  > ytterligare en hink (totalt 5 st), nyckel till skyddsrumsdörren
  > samt vid behov nyckel till dörrmittpost. Kravet på monteringsstång till monterbar pelare har varierat, så att det ibland krävts
  > en och ibland två stänger. Vid kontroll godtas det generellt att
  > det finns minst en monteringsstång då det förekommer
  > monterbara pelare.

- **SK16:4:14:05** – Genomföring med övertrycksventil  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 66–74 (tryckta sidor 64–72)

  Utdrag, kontrollpunkt 05o, 05f (ordagrant):

  > 05o Samtliga genomföringar för automatiska
  > övertrycksventiler finns i luftslussen.
  > -|-|3 Ja
  > Nej
  > A|B E Ej aktuell
  > 05o-1 Fel: Ingen övertrycksventil finns i luftslussen.
  > Åtgärd: En ny automatisk övertrycksventil ska anordnas i luftslussen enligt typlösning T05-102.
  > Mängd:
  > Typlösning: T05-102 beskriver hur ny övertrycksventil ska anordnas
  > vid saknad eller dåligt ingjuten övertrycksventil.
  > Kontroll: Kvalificerad skyddsrumssakkunnig.
  > Illustration: -
  > Kommentar: Vid monterbar luftsluss i skyddsrum typ 3 ska samtliga
  > övertrycksventiler vara placerade i luftslussen. Saknas övertrycksventil
  > i luftslussen ska en ny anordnas. Beträffande antalet övertrycksventiler, se checkpunkt 5a.

  > 05f Skruv och packning finns mellan genomföring och automatisk övertrycksventil.
  > 1|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 05f-1 Fel: Skruv saknas mellan genomföring och ventil.
  > Åtgärd: Ny skruv ska monteras. Se typlösning
  > T05-101.
  > Mängd:
  > 05f-2 Fel: Packning saknas mellan genomföring och ventil.
  > Åtgärd: Ny packning ska monteras. Se typlösning T05-
  > 101.
  > Mängd:
  > Typlösning: T05-101 beskriver hur genomföring med övertrycksventil
  > till skyddsrum utförts under olika tidsperioder samt vilka underhållsåtgärder som krävs.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 05.1-2
  > Kommentar: Kontrollen avser tätningen mellan tallriksventilen och
  > ingjutningsgods. Dessa delar kan vara demonterade och finnas i
  > förrådet. Demonterad del ska provmonteras för kontroll av att skruvhål
  > passar och att tätningen är godtagbar. Förvaringen av packningen ska
  > ske lufttätt, t.ex. i en plastförpackning. I ventiler enligt angiven illustration är packningen ibland utförd så att den inte går att observera.
  > Detta utförande godtas utan att övertrycksventilen demonteras, dvs.
  > det får antas att packningen finns där.

- **SR15:7:14** – Frånluft  
  Skyddsrum SR 15 – Handbok, PDF-sidor 98–100

  > Enligt författningskraven i kapitel 2 ska det finnas toaletter i skyddsrummet. Frånluften ska borttransporteras från skyddsrummet via toalettutrymmena och via en
  > luftsluss. Detta uppfylls med följande utförande.
  > Delsystemet för frånluft utgörs av
  > • torrklosetter
  > • luftsluss
  > • frånluftskanal
  > • genomföring genom stommen
  > • övertrycksventil
  > • splitterskydd
  > Skyddsrummet ska förses med ett utrymme för torrklosett för varje
  > påbörjat 30-tal skyddsplatser, dock minst två utrymmen. Varje
  > utrymme ska anordnas separat genom en för utrymmet samman
  > hållande stomme, där avskärmning är utförd åt alla håll och utgör
  > en sammanhållen del av utrymmets stomme. Insläpp för luft ska
  > anordnas vid golvet. Vid flera utrymmen ska dessa kunna anslutas
  > till varandra. Utförande enligt typlösning utgiven av MSB godtas.
  > Infästning ska utföras enligt 6:26.
  > Skyddsrummet ska förses med en luftsluss med en inre area om
  > minst 1,2 m2
  > . Den ska anslutas mot dörr som räknas som
  > inrymningsväg. Luftslussen ska vara utformad så att normal
  > passering inte hindras då slussning inte krävs. Om den maximala
  > arean enligt 5:22 inte överskrids ska luftslussen vara monterbar
  > och utförd i plåt eller liknande styvt material. I övriga fall ska den
  > vara fast och utförd i armerad betong. Monterbar luftsluss får inte
  > anslutas mot pardörr.
  > Mellan toalettutrymmenas överdel och luftslussen ska det anordnas en frånluftskanal. Denna ska anslutas så att det finns en
  > frånluftsöppning till varje toalettutrymme. Frånluftskanalen ska ha
  > en diameter på 160 mm. Den ska genom ett anslutningsdon
  > anslutas till luftslussen vid slussens ena sida. Luftinsläpp ska även
  > vara möjligt genom den motstående sidan i luftslussen. Utförande
  > enligt typlösning utgiven av MSB godtas.
  > Vid placering av monterbar luftsluss ska avståndet från vägghörn
  > vara tillräckligt stort för att medge montering. Anslutningsytorna
  > mellan luftslussen och väggen ska vara släta och fria från elkablar,
  > rör och dylikt.
  > I luftslussens yttervägg, dvs. skyddsrummets omslutande stomme,
  > ska det finnas genomföringar för frånluft motsvarande varje ventilationsaggregats kapacitet. Varje genomföring ska vara försedd
  > med en övertrycksventil, vilken ska placeras på motstående sida
  > till frånluftskanal så att diagonalt luftflöde genom slussen möjliggörs. Ventilens nominella luftflöde ska vara minst 300 m3
  > /h vid ett
  > högsta tryckfall av 200 Pa. Ventilerna ska placeras i nedre delen
  > av luftslussen med ett minsta inbördes centrumavstånd av 300 mm
  > och med centrum minst 600 mm över golv. Genomföringen ska
  > vara försedd med ett splitterskydd på utsidan av stommen.
  > Luftslussen, övertrycksventilen, genomföringen och splitterskyddet ska vara certifierade för ändamålet enligt 8:12. Infästning ska
  > utföras enligt 6:26.

## Öppna frågor till granskaren

### Ska "Ta bort fredsinredningen" få "Gör först: Koppla bort elcentralen för fredsbruk"?

- [ ] Granskad
- Id: `fraga.fredsinredning-el`

MCF0197 har ingen ordning mellan punkterna, och elcentralen kommer efter fredsinredningen i listan. SK 16 21c säger att installationer som ska demonteras ska ha en säkerhetsbrytare och en anvisning om hur den låses i frånslaget läge, och SR 15 7:31 att fasta elinstallationer på delar som tas bort ska kunna demonteras av personer utan fackkunskap. Säkerhetsbrytaren är inte samma sak som elcentralen för fredsbruk, så hänvisningen är inte tillagd. Granskaren avgör.

Källor:

- **SK16:4:14:21** – Elinstallationer  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 147–153 (tryckta sidor 145–151)

  Utdrag, kontrollpunkt 21c (ordagrant):

  > 21c Säkerhetsbrytare finns för installation
  > som ska demonteras.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 21c-1 Fel: Säkerhetsbrytare saknas för installation som ska
  > demonteras.
  > Åtgärd: Installation som ska demonteras ska kompletteras med säkerhetsbrytare enligt typlösning T21-102.
  > Typlösning: T21-102 beskriver hur saknad säkerhetsbrytare för
  > fredsinstallation ska anordnas.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Vid säkerhetsbrytaren ska det finnas anvisning om hur
  > denna låses i frånslaget läge. Installationer som ska demonteras kan
  > t.ex. utgöras av maskiner eller installationer i lätta mellanväggar. För
  > att dessa ska kunna tas bort på ett säkert sätt krävs säkerhetsbrytare.
  > Detta ska framgå av iordningställanderitningen.

- **SR15:7:31** – Ledningar och centraler  
  Skyddsrum SR 15 – Handbok, PDF-sidor 102–103

  > Enligt författningskraven i kapitel 2 ska det i skyddsrummet finnas ett antal funktioner
  > som försörjs med elektricitet. Elinstallationerna ska via en gruppcentral vara anslutna
  > direkt till byggnadens huvudcentral. Genomföring i skyddsrummets stomme ska
  > uppfylla kraven på tålighet. Skyddsrummet ska skyltas på ett sådant sätt att tydlig
  > information för iordningställandet och driften erhålls. Detta uppfylls med följande
  > utförande.
  > Det ska finnas en gruppcentral utrustad med skydd mot jordfel
  > inne i skyddsrummet. Denna ska endast betjäna funktioner som
  > hör till skyddsrummet och får inte placeras i luftslussen. Elinstallationer ska fördelas på skilda gruppsäkringar eller personsäkerhetsbrytare så att jordfel inte kan slå ut alla förbrukare i skyddsrummet.
  > Detta innebär att eluttagen fördelas i minst två grupper, det samma
  > gäller för skyddsrumsbelysningen. Om skyddsrummet är utrustat
  > med två fläktaggregat så ska dessa inte ligga i samma grupp.
  > Samling av olika förbrukartyper i samma grupp är tillåtet.
  > Huvudledningen till skyddsrummet ska vara ansluten till särskilda
  > säkringar i byggnadens eller byggnadsdelens huvudcentral. Vid
  > passage genom skyddsrummets stomme ska täta genomföringar
  > och ledningar som kan förslutas i sådana användas. Genomföringarna ska vara certifierade för ändamålet enligt 8:12.
  > Vid den huvudcentral som betjänar skyddsrummet ska det anges
  > på gruppschema eller skylt vilket skyddsrum som avses. Skyddsrummets gruppcentral ska vara försedd med ett gruppschema, där
  > det i klartext anges var huvudcentralen är placerad.
  > Elinstallationer får vara utförda såväl utanpåliggande som infällda.
  > Dock godtas inte utanpåliggande ledningar på anslutningsytor
  > mellan monterbar luftsluss och stomme. Rör för elledning får
  > gjutas in i skyddsrummets stomme om de förläggs mellan
  > konstruktionens ytter- och innerarmering. Ingjutning ska utföras
  > enligt 6:44 och infästning av elinstallationer enligt 6:26.
  > Fasta elinstallationer får inte finnas på konstruktioner som ska tas
  > bort vid skyddsrummets iordningställande. Undantag från detta får
  > göras för redan utförda installationer i befintliga skyddsrum under
  > förutsättning att demontering kan ske på ett säkert sätt av personer
  > utan fackkunskap.

- **MCF0197:iordningstallande:elcentral** – Koppla bort elcentral för fredsbruk om sådan finns.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 14

  > • Koppla bort elcentral för fredsbruk om sådan finns.

### Ska iordningställanderitningen vara ett steg i stället för en notering?

- [ ] Granskad
- Id: `fraga.ritning`

Stycket om ritningen står efter listan på s. 15, liksom styckena om täthet, avbrott och tips, och är därför en notering som visas överst i guiden. Som steg skulle det bryta dokumentordningen.

Källor:

- **MCF0197:iordningstallande:ritning** – Om skyddsrummet har en ritning över hur det ska ställas iordning ska den följas.  
  Till dig som äger och ska underhålla ett skyddsrum, PDF-sida 15

  > Om skyddsrummet har en ritning över hur det ska ställas iordning
  > ska den följas. Skulle ritning eller instruktioner saknas finns principer
  > för hur man går till väga i olika moment beskrivna på Myndigheten
  > för civilt försvars webbplats.

### Är "Montera de monterbara pelarna" och "Montera betongelementen i reservutgången" iordningställande och inte byggnadsändringar?

- [ ] Granskad
- Id: `fraga.pelare-reservutgang`

Båda bygger på att delarna förvaras demonterade i skyddsrumsförrådet (SK 16 11a och 08g) och monteras enligt sina instruktioner. Skyddsregel 3 förbjuder instruktioner om byggnadsändringar.

Källor:

- **SK16:4:14:11** – Monterbar pelare  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 113–117 (tryckta sidor 111–115)

  Utdrag, kontrollpunkt 11a (ordagrant):

  > 11a Antal pelare och fotplåtar är rätt. -|2|3 Ja
  > Nej
  > A|B U Ej aktuell
  > 11a-1 Fel: Pelare saknas.
  > Åtgärd: Pelare enligt typlösning T11-101 ska anskaffas. Mängd:
  > 11a-2 Fel: Fotplåt saknas.
  > Åtgärd: Fotplåt enligt typlösning T11-101 ska anskaffas.
  > Mängd:
  > Typlösning: T11-101 beskriver hur monterbar pelare utförts samt hur
  > underhåll av ingående komponenter ska ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: Figur 11.1
  > Kommentar: Det ska finnas en fotplåt till varje pelare. Samtliga monterbara pelare ska förvaras i skyddsrumsförrådet. Om pelarna inte kan
  > förvaras i det befintliga skyddsrumsförrådet godtas det att pelarna inklusive fotplåtar förvaras i ett separat varmt, torrt och låst utrymme i
  > samma byggnad. Särskild skyltning om detta ska vara utfört i skyddsrumsförrådet. Även det separata utrymmet för pelarna ska vara skyltat. Pelare ska vara cirkulära med styrdubb i topp och montageskruv i
  > botten. Nya pelare ska vara certifierade.

- **SK16:4:14:08** – Igensättning för reservutgång  
  Skyddsrumskontroll SK 16 – Handbok, PDF-sidor 89–98 (tryckta sidor 87–96)

  Utdrag, kontrollpunkt 08g (ordagrant):

  > 08g Betongelement med tillbehör är demonterade och förvarade i skyddsrumsförrådet.
  > -|2|3 Ja
  > Nej
  > A|- U Ej aktuell
  > 08g-1 Fel: Betongelement, fördelningsbalk, skruvar, muttrar
  > och träkilar är ej demonterade.
  > Åtgärd: Betongelement, fördelningsbalk, skruvar, muttrar och träkilar ska demonteras och placeras i skyddsrumsförrådet. Se typlösning T08-101.
  > Typlösning: T08-101 beskriver hur öppning för reservutgång till
  > skyddsrum utförts samt hur underhåll av ingående komponenter ska
  > ske.
  > Kontroll: Dokumenterad egenkontroll.
  > Illustration: -
  > Kommentar: Fogade element på in- och utsida skyddsrum typ 2 samt
  > motfyllda betongelement i skyddsrum typ 2 får vara kvar. Övriga,
  > inklusive betongelement i skyddsrum typ 3, får ej vara monterade utan
  > ska demonteras. Betongelementen inklusive övriga tillbehör ska
  > förvaras i skyddsrumsförrådet.

## Avsnitt i MCF0197 som inte är steg

| Avsnitt | Rubrik | Varför inget steg |
|---|---|---|
| `MCF0197:ansvar` | Vad du som ansvarar för ett skyddsrum behöver veta | Bakgrund om ägarens ansvar, ingen åtgärd vid iordningställande. |
| `MCF0197:varfor-skyddsrum` | Varför finns skyddsrum och vad ska de skydda mot? | Bakgrund, ingen åtgärd. |
| `MCF0197:agarens-skyldigheter` | Det här gäller för dig som äger ett skyddsrum | Ägarens skyldigheter i fredstid, ingen åtgärd vid iordningställande. |
| `MCF0197:skyltning` | Skyddsrummet ska alltid vara skyltat | Skyltning är ett krav i fredstid, inte ett moment i iordningställandet. |
| `MCF0197:fredsanvandning` | Skyddsrummet kan användas till annat när det är fred | Regler för fredsanvändning. Själva tömningen är steget sr15.tomning. |
| `MCF0197:underhall` | Skyddsrummet ska underhållas | Årligt underhåll i fredstid, inte iordningställande (fredstida beredskapskontroll ligger utanför PoC:n). |
| `MCF0197:utrustning` | Utrustning som ska finnas i skyddsrummet | Inledning till utrustningslistorna. Används inte som steg. |
| `MCF0197:utrustning:alla` | Exempel på utrustning och installationer som ska finnas i alla skyddsrum: | Utrustningslista, inte en åtgärd. Används som källa för villkor ("Gäller när …"). |
| `MCF0197:utrustning:vissa` | Exempel på utrustning och installationer som ska finnas i vissa skyddsrum: | Utrustningslista, inte en åtgärd. Används som källa för villkor ("Gäller när …"). |
| `MCF0197:forvaring` | Det här ska du särskilt tänka på när det gäller utrustningen i skyddsrummet: | Förvaring i fredstid, ingen åtgärd vid iordningställande. |
| `MCF0197:andringar` | Ändringar i byggnad kan påverka skyddsrummet | Gäller ändringar i byggnaden. Skyddsregel 3: inga instruktioner om byggnadsändringar. |
| `MCF0197:kontroll` | Kontroll och förenklad kontroll av skyddsrum | Myndighetens kontroll, ingen åtgärd för den som ställer i ordning. |
| `MCF0197:tillganglighet` | Skyddsrummet ska vara tillgängligt för alla när det är krig | Skyldighet att göra skyddsrummet tillgängligt och en rutin för upplåsning som ordnas i förväg. Inget moment i listan på s. 14–15. Kan bli ett steg om granskaren vill. |
| `MCF0197:iordningstallande` | Skyddsrummet ska kunna ställas i ordning på 48 timmar | Inledning till listan "Så här ställs skyddsrummet i ordning". Varje punkt i listan är ett eget avsnitt och används som steg. |
| `MCF0197:avveckling` | Skyddsrum kan endast avvecklas vid särskilda skäl | Avveckling av skyddsrum, utanför iordningställandet. |
