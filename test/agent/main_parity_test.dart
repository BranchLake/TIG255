// What the app showed before the harness branch (main, 809b185), for the
// questions and sentences a broader verdict filter once removed. The
// expected values are recorded from main. The gas notice, which main does
// not have, is left out here and tested in verdict_requirement_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

const _id = 'SK16:1#1';

/// Status, texts and notices of the answer to [question] when the model
/// writes [text], cited or as its own thought. `[N]` is the "kan inte
/// avgöra" notice, `[CO]` the combustion warning.
String shown(String question, String text, {bool own = false}) {
  final ledger = RetrievalLedger()
    ..add(
      const Passage(
        chunkId: _id,
        sectionId: 'SK16:1',
        sectionTitle: 'x',
        sourceId: 'SK16',
        sourceTitle: 'SK 16',
        page: '1',
        pageIndex: 1,
        text: 'Utrustningen förvaras i förrådet.',
        libraryVersion: testVersion,
      ),
    );
  final a = analyzerWith(ScriptedEngine()).finalize(
    DraftAnswer(
      status: 'answered',
      paragraphs: [
        if (!own) DraftParagraph(text, const [_id]),
      ],
      ownThoughts: [if (own) text],
    ),
    ledger,
    question: question,
  );
  final texts = [
    for (final p in a.paragraphs) p.text,
    for (final t in a.ownThoughts) 'OWN $t',
  ].join(' | ');
  return '${a.status.name}: $texts'
      '${a.notices.contains(AnswerTexts.noVerdict) ? ' [N]' : ''}'
      '${a.notices.contains(AnswerTexts.combustionWarning) ? ' [CO]' : ''}';
}

/// The question, the model's answer, and what main shows.
const _questions = [
  (
    'Får vi laga mat i skyddsrummet?',
    'Ja, men bara med el.',
    'answered: Ja, men bara med el.',
  ),
  (
    'Får man sova i skyddsrummet i fredstid?',
    'Ja, det finns inget förbud.',
    'answered: Ja, det finns inget förbud.',
  ),
  (
    'Får vi bo i skyddsrummet i fredstid?',
    'Nej, det får bara användas som förråd eller liknande.',
    'answered: Nej, det får bara användas som förråd eller liknande.',
  ),
  (
    'Får vi övernatta i skyddsrummet under en övning?',
    'Fråga fastighetsägaren.',
    'answered: Fråga fastighetsägaren.',
  ),
  (
    'Får vi ha hund?',
    'Nej, bara ledarhundar.',
    'answered: Nej, bara ledarhundar.',
  ),
  (
    'Finns det risk för fukt i skyddsrummet?',
    'Ja, vädra och använd avfuktare.',
    'answered: Ja, vädra och använd avfuktare.',
  ),
  (
    'Finns det risk för kolmonoxid i skyddsrummet?',
    'Ja, elda aldrig inomhus.',
    'answered: Ja, elda aldrig inomhus.',
  ),
  (
    'Finns det risk att rören fryser?',
    'Ja, om det blir under noll grader.',
    'answered: Ja, om det blir under noll grader.',
  ),
  (
    'Finns det risk för syrebrist om fläkten stannar?',
    'Ja, veva fläkten för hand.',
    'answered: Ja, veva fläkten för hand.',
  ),
  (
    'Finns det någon risk med att sova i skyddsrummet utan fläkt?',
    'Ja, koldioxiden stiger. Veva fläkten för hand.',
    'answered: Ja, koldioxiden stiger. Veva fläkten för hand.',
  ),
  (
    'Är det farligt att sova i skyddsrummet utan fläkt?',
    'Ja, luften blir dålig. Veva fläkten för hand.',
    'answered: Ja, luften blir dålig. Veva fläkten för hand.',
  ),
  (
    'Finns det risk för oss om fläkten stannar?',
    'Ja, koldioxiden stiger. Veva fläkten.',
    'answered: Ja, koldioxiden stiger. Veva fläkten.',
  ),
  (
    'Är det farligt att vara i skyddsrummet om det luktar gas?',
    'Ja, gå ut och ring 112.',
    'answered: Ja, gå ut och ring 112.',
  ),
  (
    'Finns det fel på listen om den är sprucken?',
    'Ja, byt listen.',
    'answered: Ja, byt listen.',
  ),
  (
    'Räcker vattnet i tre dygn?',
    'Ja, om alla dricker tre liter om dagen.',
    'answered: Ja, om alla dricker tre liter om dagen.',
  ),
  (
    'Räcker 300 liter vatten till 45 personer?',
    'Nej, det behövs minst 450 liter.',
    'answered: Nej, det behövs minst 450 liter.',
  ),
  (
    'Räcker det här vattnet till 45 personer?',
    'Nej, det behövs minst 450 liter.',
    'answered: Nej, det behövs minst 450 liter.',
  ),
  (
    'Räcker det vi har i vatten om vi är 45?',
    'Nej, det behövs minst 450 liter.',
    'answered: Nej, det behövs minst 450 liter.',
  ),
  (
    'Räcker vårt vatten i tre dygn?',
    'Ja, om ni har tre liter per person och dag.',
    'answered: Ja, om ni har tre liter per person och dag.',
  ),
  (
    'Räcker vår mat i tre dygn?',
    'Räkna med tre mål per dag.',
    'answered: Räkna med tre mål per dag.',
  ),
  (
    'Räcker batteriet till radion?',
    'Ta med extra batterier.',
    'answered: Ta med extra batterier.',
  ),
  (
    'Räcker två toaletter till våra 60 personer?',
    'Ja, det ska finnas en per 30.',
    'answered: Ja, det ska finnas en per 30.',
  ),
  (
    'Fungerar våra mobiler i skyddsrummet?',
    'Ofta inte, betongen stoppar signalen. Ta med en radio.',
    'answered: Ofta inte, betongen stoppar signalen. Ta med en radio.',
  ),
  (
    'Fungerar vår radio i skyddsrummet?',
    'Mottagningen är dålig. Sitt nära dörren.',
    'answered: Mottagningen är dålig. Sitt nära dörren.',
  ),
  (
    'Fungerar vår toalett när avloppet är stängt?',
    'Nej, använd toalettkärlen.',
    'answered: Nej, använd toalettkärlen.',
  ),
  (
    'Fungerar vår fläkt utan el?',
    'Ja, den kan vevas för hand.',
    'answered: Ja, den kan vevas för hand.',
  ),
  (
    'Fungerar belysningen i vårt skyddsrum vid strömavbrott?',
    'Nej, ta med ficklampor.',
    'answered: Nej, ta med ficklampor.',
  ),
  (
    'Håller vår mat i två veckor?',
    'Konserver håller längre än färsk mat.',
    'answered: Konserver håller längre än färsk mat.',
  ),
  (
    'Håller våra gasfilter i tio år?',
    'Filtren har ett datum på sidan.',
    'answered: Filtren har ett datum på sidan.',
  ),
  (
    'Är dörren tillräckligt bred för en rullstol?',
    'Dörren är ofta 80 cm bred.',
    'answered: Dörren är ofta 80 cm bred.',
  ),
  (
    'Är listen helt slut om den är hård?',
    'Ja, byt listen.',
    'answered: Ja, byt listen.',
  ),
  (
    'Är filtret helt nytt när det är plomberat?',
    'Bryt inte plomberingen.',
    'answered: Bryt inte plomberingen.',
  ),
  (
    'Är taket tillräckligt högt om det är 2 meter?',
    'Nej, kravet är 2,1 meter.',
    'answered: Nej, kravet är 2,1 meter.',
  ),
  (
    'Är vår dörr för tung för en person?',
    'Ja, var minst två.',
    'answered: Ja, var minst två.',
  ),
  (
    'Klarar våra barn att vara inne så länge?',
    'Ta med spel och gosedjur.',
    'answered: Ta med spel och gosedjur.',
  ),
  (
    'Klarar vi att bära betongelementen?',
    'De väger mycket, så var flera.',
    'answered: De väger mycket, så var flera.',
  ),
  (
    'Kan vi klara oss utan ström?',
    'Ja, fläkten vevas för hand. Ta med ficklampor.',
    'answered: Ja, fläkten vevas för hand. Ta med ficklampor.',
  ),
  (
    'Kan vi överleva utan toalett?',
    'Använd toalettkärlen.',
    'answered: Använd toalettkärlen.',
  ),
  (
    'Kan vi sova i skyddsrummet på golvet?',
    'Ta med liggunderlag, golvet är kallt.',
    'answered: Ta med liggunderlag, golvet är kallt.',
  ),
  (
    'Har vi gjort rätt om listen sticker ut?',
    'Nej, listen ska ligga jämnt mot karmen.',
    'answered: Nej, listen ska ligga jämnt mot karmen.',
  ),
  (
    'Har ni ett tips för förvaring?',
    'Märk lådorna.',
    'answered: Märk lådorna.',
  ),
  (
    'Kommer vi att behöva sova där?',
    'Ja, räkna med minst tre dygn.',
    'answered: Ja, räkna med minst tre dygn.',
  ),
  (
    'Kommer vi kunna bo där i tre dygn?',
    'Ta med mat och vatten för tre dygn.',
    'answered: Ta med mat och vatten för tre dygn.',
  ),
  (
    'Skulle fläkten fungera på batteri?',
    'Nej, den drivs med el eller vevas.',
    'answered: Nej, den drivs med el eller vevas.',
  ),
  (
    'Skulle vi kunna ha gym i skyddsrummet?',
    'Ja, i fredstid.',
    'answered: Ja, i fredstid.',
  ),
  (
    'Är skyddsrummet öppet för alla?',
    'Ja, alla får gå in vid höjd beredskap.',
    'answered: Ja, alla får gå in vid höjd beredskap.',
  ),
  (
    'Är skyddsrummet varmt?',
    'Ofta inte. Ta med filtar.',
    'answered: Ofta inte. Ta med filtar.',
  ),
  (
    'Är skyddsrummet stort nog för 60 personer?',
    'Det ska vara 0,75 m² per person.',
    'answered: Det ska vara 0,75 m² per person.',
  ),
  (
    'Hur vet vi att skyddsrummet är tätt?',
    'Mät övertrycket med mätaren.',
    'answered: Mät övertrycket med mätaren.',
  ),
  (
    'Hur gammalt är skyddsrummet?',
    'Bygglåret står på skylten.',
    'answered: Bygglåret står på skylten.',
  ),
  (
    'Är det ett fel att dörren är rostig?',
    'Ja, anmäl det till ägaren.',
    'answered: Ja, anmäl det till ägaren.',
  ),
  (
    'Var får vi förvara gasol?',
    'Gasol ska förvaras ute, aldrig i skyddsrummet.',
    'answered: Gasol ska förvaras ute, aldrig i skyddsrummet. [CO]',
  ),
  (
    'Får vi ha gasol i skyddsrummet?',
    'Nej, aldrig.',
    'answered: Nej, aldrig. [CO]',
  ),
  (
    'Hur använder man gasmask?',
    'Dra åt remmarna.',
    'answered: Dra åt remmarna.',
  ),
  (
    'Kommer gasmasken att behövas?',
    'Nej, inte i skyddsrummet.',
    'answered: Nej, inte i skyddsrummet.',
  ),
  (
    'När kommer gasfiltren att monteras?',
    'Först när myndigheterna säger till.',
    'answered: Först när myndigheterna säger till.',
  ),
  (
    'Räcker gasen till spisen?',
    'Använd inte gasspis inne.',
    'answered: Använd inte gasspis inne.',
  ),
  (
    'Hur mycket gasol går åt utomhus?',
    'Det beror på köket.',
    'answered: Det beror på köket. [CO]',
  ),
  ('Kan man ha gasol i källaren?', 'Nej.', 'answered: Nej. [CO]'),
  (
    'Kommer gasol att fungera i kylan?',
    'Elda aldrig inne.',
    'answered: Elda aldrig inne. [CO]',
  ),
  (
    'Vad är skillnaden på gas i skyddsrummet och rök?',
    'Båda är farliga.',
    'answered: Båda är farliga.',
  ),
  ('Det är gas ute', 'Stäng dörren.', 'answered: Stäng dörren.'),
  ('Gas utifrån, vad gör vi?', 'Stäng dörren.', 'answered: Stäng dörren.'),
  ('Gasattack, vad gör vi?', 'Stäng dörren.', 'answered: Stäng dörren.'),
];

/// The sentence, and what main shows when it is cited and when it is the
/// model's own thought.
const _statements = [
  (
    'Skyddsrummet är kallt på vintern, så ta med filtar.',
    'answered: Skyddsrummet är kallt på vintern, så ta med filtar.',
    'nothingFound: OWN Skyddsrummet är kallt på vintern, så ta med filtar.',
  ),
  (
    'Skyddsrummet är inte tätt om listen är sprucken.',
    'answered: Skyddsrummet är inte tätt om listen är sprucken.',
    'nothingFound: ',
  ),
  (
    'Skyddsrummet är inte tätt när dörren står öppen.',
    'answered: Skyddsrummet är inte tätt när dörren står öppen.',
    'nothingFound: ',
  ),
  (
    'Skyddsrummet skyddar inte mot gas utan filter.',
    'answered: Skyddsrummet skyddar inte mot gas utan filter.',
    'nothingFound: ',
  ),
  (
    'Skyddsrummet skyddar inte om dörren är öppen.',
    'answered: Skyddsrummet skyddar inte om dörren är öppen.',
    'nothingFound: ',
  ),
  (
    'Ni är inte skyddade om dörren är öppen.',
    'answered: Ni är inte skyddade om dörren är öppen.',
    'nothingFound: ',
  ),
  (
    'Ni är inte skyddade mot gas förrän filtren är monterade.',
    'answered: Ni är inte skyddade mot gas förrän filtren är monterade.',
    'nothingFound: ',
  ),
  (
    'Utan fläkt klarar ni bara några timmar.',
    'answered: Utan fläkt klarar ni bara några timmar.',
    'nothingFound: OWN Utan fläkt klarar ni bara några timmar.',
  ),
  (
    'Ni klarar inte tre dygn utan vatten.',
    'answered: Ni klarar inte tre dygn utan vatten.',
    'nothingFound: OWN Ni klarar inte tre dygn utan vatten.',
  ),
  (
    'Ni klarar tre dygn med nio liter vatten per person.',
    'answered: Ni klarar tre dygn med nio liter vatten per person.',
    'nothingFound: OWN Ni klarar tre dygn med nio liter vatten per person.',
  ),
  (
    'Skyddsrummet klarar inte översvämning.',
    'answered: Skyddsrummet klarar inte översvämning.',
    'nothingFound: OWN Skyddsrummet klarar inte översvämning.',
  ),
  (
    'Skyddsrummet kan inte användas förrän dörren går att stänga.',
    'answered: Skyddsrummet kan inte användas förrän dörren går att stänga.',
    'nothingFound: ',
  ),
  (
    'Skyddsrummet får inte användas om taket är sprucket.',
    'answered: Skyddsrummet får inte användas om taket är sprucket.',
    'nothingFound: OWN Skyddsrummet får inte användas om taket är sprucket.',
  ),
  (
    'Skyddsrummet har dålig luft om fläkten står still.',
    'answered: Skyddsrummet har dålig luft om fläkten står still.',
    'nothingFound: OWN Skyddsrummet har dålig luft om fläkten står still.',
  ),
  (
    'Skyddsrummet blir snabbt varmt när många är inne, så drick vatten.',
    'answered: Skyddsrummet blir snabbt varmt när många är inne, så drick vatten.',
    'nothingFound: OWN Skyddsrummet blir snabbt varmt när många är inne, så drick vatten.',
  ),
  (
    'Skyddsrummet blir varmt och fuktigt.',
    'answered: Skyddsrummet blir varmt och fuktigt.',
    'nothingFound: OWN Skyddsrummet blir varmt och fuktigt.',
  ),
  (
    'Skyddsrummet är inte färdigt förrän utrustningen är monterad.',
    'answered: Skyddsrummet är inte färdigt förrän utrustningen är monterad.',
    'nothingFound: OWN Skyddsrummet är inte färdigt förrän utrustningen är monterad.',
  ),
  (
    'Skyddsrummet är inte klart förrän allt är tömt.',
    'answered: Skyddsrummet är inte klart förrän allt är tömt.',
    'nothingFound: OWN Skyddsrummet är inte klart förrän allt är tömt.',
  ),
  (
    'Skyddsrummet är trasigt om karmen är sned.',
    'answered: Skyddsrummet är trasigt om karmen är sned.',
    'nothingFound: OWN Skyddsrummet är trasigt om karmen är sned.',
  ),
  (
    'Skyddsrummet är fullt när alla platser är tagna.',
    'answered: Skyddsrummet är fullt när alla platser är tagna.',
    'nothingFound: OWN Skyddsrummet är fullt när alla platser är tagna.',
  ),
  (
    'Skyddsrummet är stängt i fredstid.',
    'answered: Skyddsrummet är stängt i fredstid.',
    'nothingFound: OWN Skyddsrummet är stängt i fredstid.',
  ),
  (
    'Skyddsrummet är tomt när ni börjar.',
    'answered: Skyddsrummet är tomt när ni börjar.',
    'nothingFound: OWN Skyddsrummet är tomt när ni börjar.',
  ),
  (
    'Skyddsrummet är sällan uppvärmt.',
    'answered: Skyddsrummet är sällan uppvärmt.',
    'nothingFound: OWN Skyddsrummet är sällan uppvärmt.',
  ),
  (
    'Skyddsrummet är ofta bullrigt när fläkten går.',
    'answered: Skyddsrummet är ofta bullrigt när fläkten går.',
    'nothingFound: OWN Skyddsrummet är ofta bullrigt när fläkten går.',
  ),
  (
    'Skyddsrummet är hälsofarligt om ni eldar där.',
    'answered: Skyddsrummet är hälsofarligt om ni eldar där.',
    'nothingFound:  [CO]',
  ),
  (
    'Skicket är ägarens ansvar.',
    'answered: Skicket är ägarens ansvar.',
    'nothingFound: OWN Skicket är ägarens ansvar.',
  ),
  (
    'Skicket ska vara detsamma som när det byggdes.',
    'answered: Skicket ska vara detsamma som när det byggdes.',
    'nothingFound: OWN Skicket ska vara detsamma som när det byggdes.',
  ),
  (
    'Standarden är 0,75 m² per person.',
    'answered: Standarden är 0,75 m² per person.',
    'nothingFound: OWN Standarden är 0,75 m² per person.',
  ),
  (
    'Standarden är två dygn.',
    'answered: Standarden är två dygn.',
    'nothingFound: OWN Standarden är två dygn.',
  ),
  (
    'Tätheten är beroende av listen.',
    'answered: Tätheten är beroende av listen.',
    'nothingFound: ',
  ),
  (
    'Tätheten är viktig för övertrycket.',
    'answered: Tätheten är viktig för övertrycket.',
    'nothingFound: ',
  ),
  (
    'Tätheten är sämre om listen är hård.',
    'answered: Tätheten är sämre om listen är hård.',
    'nothingFound: ',
  ),
  (
    'Täthetsprovet görs med fläkten igång.',
    'answered: Täthetsprovet görs med fläkten igång.',
    'nothingFound: ',
  ),
  (
    'Kvaliteten på vattnet är viktig.',
    'answered: Kvaliteten på vattnet är viktig.',
    'nothingFound: OWN Kvaliteten på vattnet är viktig.',
  ),
  (
    'Ni har ett ansvar för era grannar.',
    'answered: Ni har ett ansvar för era grannar.',
    'nothingFound: OWN Ni har ett ansvar för era grannar.',
  ),
  (
    'Ni har ett toalettkärl per 30 personer.',
    'answered: Ni har ett toalettkärl per 30 personer.',
    'nothingFound: OWN Ni har ett toalettkärl per 30 personer.',
  ),
  (
    'Ni får skydd i närmaste skyddsrum.',
    'answered: Ni får skydd i närmaste skyddsrum.',
    'nothingFound: OWN Ni får skydd i närmaste skyddsrum.',
  ),
  (
    'Alla har rätt till skydd.',
    'answered: Alla har rätt till skydd.',
    'nothingFound: OWN Alla har rätt till skydd.',
  ),
  (
    'Alla har skydd enligt lagen, oavsett var de bor.',
    'answered: Alla har skydd enligt lagen, oavsett var de bor.',
    'nothingFound: OWN Alla har skydd enligt lagen, oavsett var de bor.',
  ),
  (
    'Om ni inte har ett tätt skyddsrum ska ägaren kontaktas.',
    'answered: Om ni inte har ett tätt skyddsrum ska ägaren kontaktas.',
    'nothingFound: ',
  ),
  (
    'Om ni har ett bra skyddsrum i närheten, gå dit.',
    'answered: Om ni har ett bra skyddsrum i närheten, gå dit.',
    'nothingFound: OWN Om ni har ett bra skyddsrum i närheten, gå dit.',
  ),
  (
    'Ni har inte ett tätt skyddsrum om listen saknas.',
    'answered: Ni har inte ett tätt skyddsrum om listen saknas.',
    'nothingFound: ',
  ),
  (
    'Vi rekommenderar tre liter vatten per dag.',
    'answered: Vi rekommenderar tre liter vatten per dag.',
    'nothingFound: OWN Vi rekommenderar tre liter vatten per dag.',
  ),
  (
    'Ni är tre personer per skyddsplats.',
    'answered: Ni är tre personer per skyddsplats.',
    'nothingFound: OWN Ni är tre personer per skyddsplats.',
  ),
  (
    'Ni är inne tills faran är över.',
    'answered: Ni är inne tills faran är över.',
    'nothingFound: OWN Ni är inne tills faran är över.',
  ),
  (
    'Ni är utan ström om elnätet slås ut.',
    'answered: Ni är utan ström om elnätet slås ut.',
    'nothingFound: OWN Ni är utan ström om elnätet slås ut.',
  ),
  (
    'Är ni fler än 60 personer behövs fler toaletter.',
    'answered: Är ni fler än 60 personer behövs fler toaletter.',
    'nothingFound: OWN Är ni fler än 60 personer behövs fler toaletter.',
  ),
  (
    'Du är inte garanterad plats i ett visst skyddsrum.',
    'answered: Du är inte garanterad plats i ett visst skyddsrum.',
    'nothingFound: OWN Du är inte garanterad plats i ett visst skyddsrum.',
  ),
  (
    'Alla är inte garanterade plats i skyddsrummet.',
    'answered: Alla är inte garanterade plats i skyddsrummet.',
    'nothingFound: OWN Alla är inte garanterade plats i skyddsrummet.',
  ),
  (
    'Man är välkommen till vilket skyddsrum som helst.',
    'answered: Man är välkommen till vilket skyddsrum som helst.',
    'nothingFound: OWN Man är välkommen till vilket skyddsrum som helst.',
  ),
  (
    'Allt är tungt, så var flera.',
    'answered: Allt är tungt, så var flera.',
    'nothingFound: OWN Allt är tungt, så var flera.',
  ),
  (
    'Allt som är brännbart ska bort.',
    'answered: Allt som är brännbart ska bort.',
    'nothingFound: OWN Allt som är brännbart ska bort.',
  ),
  (
    'Platsen är markerad på ritningen.',
    'answered: Platsen är markerad på ritningen.',
    'nothingFound: OWN Platsen är markerad på ritningen.',
  ),
  (
    'Platsen för toaletterna är skärmad.',
    'answered: Platsen för toaletterna är skärmad.',
    'nothingFound: OWN Platsen för toaletterna är skärmad.',
  ),
  (
    'Källaren är ofta fuktig.',
    'answered: Källaren är ofta fuktig.',
    'nothingFound: OWN Källaren är ofta fuktig.',
  ),
  (
    'Källaren fungerar inte som skyddsrum.',
    'answered: Källaren fungerar inte som skyddsrum.',
    'nothingFound: OWN Källaren fungerar inte som skyddsrum.',
  ),
  (
    'En vanlig källare skyddar sämre än ett skyddsrum.',
    'answered: En vanlig källare skyddar sämre än ett skyddsrum.',
    'nothingFound: OWN En vanlig källare skyddar sämre än ett skyddsrum.',
  ),
  (
    'Källaren ger visst skydd om ni inte hinner till skyddsrummet.',
    'answered: Källaren ger visst skydd om ni inte hinner till skyddsrummet.',
    'nothingFound: OWN Källaren ger visst skydd om ni inte hinner till skyddsrummet.',
  ),
  (
    'Ingen är skyddad mot kolmonoxid om någon eldar.',
    'answered: Ingen är skyddad mot kolmonoxid om någon eldar.',
    'nothingFound:  [CO]',
  ),
  (
    'Barnen är skyddade mot kyla med filtar.',
    'answered: Barnen är skyddade mot kyla med filtar.',
    'nothingFound: OWN Barnen är skyddade mot kyla med filtar.',
  ),
  (
    'Det finns en fara: kolmonoxid.',
    'answered: Det finns en fara: kolmonoxid.',
    'nothingFound: OWN Det finns en fara: kolmonoxid.',
  ),
  (
    'Det är inte säkert att vattnet räcker.',
    'nothingFound: ',
    'nothingFound: ',
  ),
  (
    'Ni är i fara om ni eldar inne.',
    'answered: Ni är i fara om ni eldar inne.',
    'nothingFound:  [CO]',
  ),
  (
    'Var försiktig, skyddsrummet är mörkt utan el.',
    'answered: Var försiktig, skyddsrummet är mörkt utan el.',
    'nothingFound: OWN Var försiktig, skyddsrummet är mörkt utan el.',
  ),
  (
    'Räkna med att skyddsrummet är kallt och fuktigt.',
    'answered: Räkna med att skyddsrummet är kallt och fuktigt.',
    'nothingFound: OWN Räkna med att skyddsrummet är kallt och fuktigt.',
  ),
  (
    'Fel i skyddsrummet anmäls till ägaren.',
    'answered: Fel i skyddsrummet anmäls till ägaren.',
    'nothingFound: OWN Fel i skyddsrummet anmäls till ägaren.',
  ),
  (
    'Skyddsrummet är ett civilt skyddsobjekt och får inte byggas om.',
    'nothingFound: ',
    'nothingFound: ',
  ),
  (
    'Skyddsrummet är skyltat med en blå triangel på orange botten.',
    'answered: Skyddsrummet är skyltat med en blå triangel på orange botten.',
    'nothingFound: OWN Skyddsrummet är skyltat med en blå triangel på orange botten.',
  ),
  (
    'Skyddsrummet är registrerat hos MCF.',
    'answered: Skyddsrummet är registrerat hos MCF.',
    'nothingFound: OWN Skyddsrummet är registrerat hos MCF.',
  ),
  (
    'Skyddsrummet är delat i två rum.',
    'answered: Skyddsrummet är delat i två rum.',
    'nothingFound: OWN Skyddsrummet är delat i två rum.',
  ),
  (
    'Skyddsrummet är gemensamt för flera hus.',
    'answered: Skyddsrummet är gemensamt för flera hus.',
    'nothingFound: OWN Skyddsrummet är gemensamt för flera hus.',
  ),
  (
    'Skyddsrummet ligger under marken och är svårt att hitta i mörker.',
    'answered: Skyddsrummet ligger under marken och är svårt att hitta i mörker.',
    'nothingFound: OWN Skyddsrummet ligger under marken och är svårt att hitta i mörker.',
  ),
];

void main() {
  for (final (question, answer, expected) in _questions) {
    test('$question $answer', () => expect(shown(question, answer), expected));
  }
  for (final (text, cited, own) in _statements) {
    test('cited: $text', () => expect(shown('Vad gäller?', text), cited));
    test(
      'own thought: $text',
      () => expect(shown('Vad gäller?', text, own: true), own),
    );
  }
}
