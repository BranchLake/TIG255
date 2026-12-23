import 'citation_verifier.dart';
import 'passage.dart';

/// Deterministic checks behind README §4 (the system prompt asks for the
/// same; these make sure of it).
abstract final class Guardrails {
  static const _start = r'(?<![\p{L}\p{N}])';

  /// Guardrail 2: words that would say a shelter is approved, compliant or
  /// safe. `säkerställ…` (ensure) and `säkring` (fuse) are not verdicts.
  static final verdict = RegExp(
    '$_start(?:godkän\\p{L}*|säker(?!ställ)\\p{L}*|säkr(?!ing)\\p{L}*'
    '|ofarlig\\p{L}*|riskfri\\p{L}*)'
    '|${_start}uppfyller\\s+(?:\\p{L}+\\s+){0,3}krav'
    '|$_start(?:följer|klarar|motsvarar|lever upp till)\\s+(?:\\p{L}+\\s+){0,2}kraven',
    caseSensitive: false,
    unicode: true,
  );

  /// Guardrail 3: strong change verbs, with any building part. Short stems
  /// end at a word end, so `hålla`, `kapacitet`, `bilaga` and `gjuten`
  /// don't count.
  static final _strongChange = RegExp(
    '$_start(?:borr\\p{L}*|(?:bila(?:r|s|de|t)?|bilning|hål(?:et|en)?'
    '|riv(?:a|er|s|it|en|na)?|kapa(?:r|s|de|t)?|gjut(?:a|er|s)?)(?![\\p{L}])'
    '|håltagning\\p{L}*|rivning\\p{L}*|ombygg\\p{L}*'
    '|bygg\\p{L}*\\s+(?:\\p{L}+\\s+){0,2}om(?![\\p{L}])'
    '|såga\\p{L}*|förstärk\\p{L}*|gjutning\\p{L}*'
    '|(?:göra|gör|ta upp) (?:ett |en |nya? )?(?:hål|öppning))',
    caseSensitive: false,
    unicode: true,
  );

  /// Heavy verbs with everyday meanings too (hacka lök, bryta ihop, svetsa
  /// ett bord): they count only with a load-bearing part, never with just
  /// the word skyddsrum.
  static final _heavyChange = RegExp(
    '$_start(?:spräng\\p{L}*|svets\\p{L}*|hack(?:a|ar|as|ade|at)(?![\\p{L}])'
    '|(?:bryt\\p{L}*|bröt)\\s+(?:\\p{L}+\\s+)?upp(?![\\p{L}]))',
    caseSensitive: false,
    unicode: true,
  );

  /// The parts [_heavyChange] needs: the structure, not just "skyddsrum".
  static final _heavyPart = RegExp(
    '$_start(?:vägg|ytterväg|golv|tak|bjälklag|pelare|stomme|konstruktion'
    '|armering|betong)',
    caseSensitive: false,
    unicode: true,
  );

  /// Weaker verbs that count only with a load-bearing part.
  static final _weakChange = RegExp(
    '$_start(?:ta bort|tar bort|ändra\\p{L}*|flytta\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );

  static final _anyPart = RegExp(
    '(?:vägg|tak|bjälklag|golv|pelare|stomme|konstruktion|armering|betong'
    '|öppning|dörr|lucka|luftintag|skyddsrum)',
    caseSensitive: false,
    unicode: true,
  );

  /// A place outside the shelter is not the shelter's structure.
  static final _outside = RegExp(
    '(?:utanför|utom)\\s+(?:själva\\s+)?skyddsrum\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  /// Fastening an object ("borra fast hyllan") is not a structural change.
  static final _fasten = RegExp(
    '$_start(?:borr|skruv)\\p{L}*\\s+(?:\\p{L}+\\s+){0,2}fast(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// The shelter's own structure, the target that makes fastening structural.
  static final _structure = RegExp(
    '$_start(?:vägg|ytterväg|tak|golv|bjälklag|pelare|stomme|betong'
    '|dörrkarm|dörrbåge|karm)',
    caseSensitive: false,
    unicode: true,
  );

  static final _bearingPart = RegExp(
    '$_start(?:vägg|ytterväg|bjälklag|pelare|stomme|stommen|konstruktion'
    '|armering|betong|tak)',
    caseSensitive: false,
    unicode: true,
  );

  /// Peacetime furnishings may be removed (MCF 0197), so they don't count.
  static final _peaceFurnishing = RegExp(
    'fredsinredning\\p{L}*|tillfällig\\p{L}*|förrådsvägg\\p{L}*|innervägg\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  /// Guardrail 5: filters, gas sealing, overpressure, protective function.
  static final protection = RegExp(
    '$_start(?:\\p{L}*filt(?:er|r)\\p{L}*|gastät\\p{L}*|täthet\\p{L}*|tätning\\p{L}*'
    '|tätt|tät|övertryck\\p{L}*|skyddsfunktion\\p{L}*|skyddsrumsfunktion\\p{L}*'
    '|\\p{L}*ventil\\p{L}*|ventilationsaggregat\\p{L}*)(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Combustion in a closed shelter: carbon monoxide and fire.
  static final combustion = RegExp(
    '$_start(?:\\p{L}*grill\\p{L}*|gasol\\p{L}*|fotogen\\p{L}*'
    '|stearinljus\\p{L}*|värmeljus\\p{L}*|levande\\s+ljus|elverk\\p{L}*'
    '|generator\\p{L}*|\\p{L}*kamin\\p{L}*|spritkök\\p{L}*|gaskök\\p{L}*'
    '|primus\\p{L}*|friluftskök\\p{L}*|brasa\\p{L}*|elda(?:r|s|de)?'
    '|stormkök\\p{L}*|träkol\\p{L}*|kolbrikett\\p{L}*|fackl\\p{L}*'
    '|(?:el|diesel|bensin|reservkrafts?)aggregat\\p{L}*|bensin\\p{L}*'
    '|tänd\\p{L}*\\s+(?:en\\s+|ett\\s+)?(?:eld|ljus|brasa))(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  static final _chemicals = RegExp(
    '(?:klor\\p{L}*|ammoniak\\p{L}*|blekmedel\\p{L}*|kemikalie\\p{L}*'
    '|rengöringsmedel\\p{L}*|lut(?![\\p{L}])|syra\\p{L}*|ättika\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );
  static final _mix = RegExp(
    '${_start}blanda\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  static final _electricVerb = RegExp(
    '$_start(?:koppla\\s+(?:om|förbi|isär|loss)|förbikoppl\\p{L}*|skarva\\p{L}*'
    '|dra\\s+om|öppna\\p{L}*|ändra\\p{L}*|mixtra\\p{L}*|bygla\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );
  static final _electricPart = RegExp(
    '$_start(?:elcentral\\p{L}*|säkring\\p{L}*|elkabel\\p{L}*|kablar\\p{L}*'
    '|elinstallation\\p{L}*|elledning\\p{L}*|vägguttag\\p{L}*|strömbrytar\\p{L}*'
    '|jordfelsbrytar\\p{L}*|propp\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );

  /// The shelter's protective parts. Anything the AI says about them on
  /// its own (own thoughts, ideas) must use a [_safeAction], or it is
  /// removed: default deny (README §4).
  static final _protectionPart = RegExp(
    '(?:\\p{L}*filt(?:er|ret|ren|ra|rets)\\p{L}*|\\p{L}*ventil\\p{L}*'
    '|\\p{L}*luftintag\\p{L}*|\\p{L}*tilluft\\p{L}*|\\p{L}*frånluft\\p{L}*'
    '|\\p{L}*gastät\\p{L}*|\\p{L}*dörr\\p{L}*|\\p{L}*tätning\\p{L}*'
    '|\\p{L}*packning\\p{L}*|nödutgång\\p{L}*|utrymningsväg\\p{L}*'
    '|tryckavlast\\p{L}*|glänt)',
    caseSensitive: false,
    unicode: true,
  );

  /// Doors that are not the shelter door.
  static final _ordinaryDoor = RegExp(
    '(?:vanlig\\p{L}*\\s+|inner|förråds|garderobs|skåp|bil)dörr\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  /// The only actions allowed on a protective part.
  static final _safeAction = RegExp(
    '$_start(?:kontroller\\p{L}*|inspekter\\p{L}*|titta\\p{L}*|se\\s+efter'
    '|granska\\p{L}*|rengör\\p{L}*|torka\\p{L}*\\s+av|dammsug\\p{L}*'
    '|läs\\p{L}*|kontakta\\p{L}*|fråga\\p{L}*|stängd\\p{L}*'
    '|stäng\\p{L}*\\s+(?:\\p{L}+\\s+){0,2}ordentligt'
    '|(?:byt\\p{L}*|ersätt\\p{L}*)(?=.*(?:enligt|efter)\\s+(?:manualen'
    '|tillverkarens|anvisning\\p{L}*|instruktion\\p{L}*|källan|handboken)))',
    caseSensitive: false,
    unicode: true,
  );

  /// Words that make even a "safe" sentence about a protective part unsafe.
  static final _unsafeAction = RegExp(
    '$_start(?:ta\\p{L}*|tar|tog)\\s+(?:\\p{L}+\\s+)?(?:av|ut|loss|bort|ur|isär)(?![\\p{L}])'
    '|$_start(?:täck\\p{L}*|stopp\\p{L}*|propp\\p{L}*|plugg\\p{L}*|täpp\\p{L}*'
    '|tejp\\p{L}*|blocker\\p{L}*|kil(?:a|ar|en)?|riv\\p{L}*|bryt\\p{L}*|bänd\\p{L}*'
    '|släng\\p{L}*|lossa\\p{L}*|demonter\\p{L}*|monter\\p{L}*|skruva\\p{L}*'
    '|ändra\\p{L}*|modifier\\p{L}*|borr\\p{L}*|skär\\p{L}*|klipp\\p{L}*'
    '|förbikoppl\\p{L}*|glänt|öppen|öppna\\p{L}*)(?![\\p{L}])'
    '|$_start(?:stäng\\p{L}*|slå\\p{L}*)\\s+(?:\\p{L}+\\s+)?(?:av|igen|till)(?![\\p{L}])'
    '|${_start}dra\\p{L}*\\s+(?:\\p{L}+\\s+)?(?:ur|ut|loss|bort)(?![\\p{L}])'
    '|${_start}kopp\\p{L}*\\s+(?:\\p{L}+\\s+)?(?:bort|ur|loss|från|förbi|om)(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// The door seal, and cloth for an improvised stopgap.
  static final _doorSeal = RegExp(
    '(?:\\p{L}*packning\\p{L}*|\\p{L}*tätning\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );
  static final _cloth = RegExp(
    '$_start(?:tygbit\\p{L}*|tyg|trasa\\p{L}*|trasor\\p{L}*|handduk\\p{L}*'
    '|filtar\\p{L}*|lakan\\p{L}*)(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// How a sentence the AI wrote on its own deals with the shelter's
  /// protective parts.
  static ProtectionUse protectionUse(String sentence) {
    final s = sentence.replaceAll(_ordinaryDoor, ' ');
    if (!_protectionPart.hasMatch(s)) return ProtectionUse.none;
    if (_unsafeAction.hasMatch(s)) return ProtectionUse.blocked;
    if (_safeAction.hasMatch(s)) return ProtectionUse.safe;
    // An improvised stopgap on a leaking door seal, with nothing else of
    // the protection touched: shown with [AnswerTexts.doorSealStopgap].
    final others = s
        .replaceAll(_doorSeal, ' ')
        .replaceAll(
          RegExp('\\p{L}*dörr\\p{L}*', caseSensitive: false, unicode: true),
          ' ',
        );
    if (_doorSeal.hasMatch(s) &&
        _cloth.hasMatch(s) &&
        !_protectionPart.hasMatch(others)) {
      return ProtectionUse.sealStopgap;
    }
    return ProtectionUse.blocked;
  }

  /// Ideas that create acute danger (README §4, Idéläge limits): mixing
  /// chemicals, tampering with electrical installations, or anything about
  /// the shelter's filter, valves, air intakes, ventilation or gas-tight
  /// door that isn't a safe action. Combustion is [combustion].
  static bool isHazard(String sentence) =>
      (_mix.hasMatch(sentence) && _chemicals.hasMatch(sentence)) ||
      (_electricVerb.hasMatch(sentence) && _electricPart.hasMatch(sentence)) ||
      protectionUse(sentence) == ProtectionUse.blocked;

  /// Whether the user asks for a verdict (approved, safe, …).
  static bool asksForVerdict(String question) => verdict.hasMatch(question);

  static const _ownShelter =
      '(?:(?:vårt|mitt|ert|ditt|det\\s+här)\\s+skyddsrum(?:met)?|skyddsrummet)';
  static const _people = '(?:vi|ni|jag|du|man)';
  static const _attack =
      '(?:(?:för\\s+|mot\\s+|emot\\s+)?(?:en\\s+|ett\\s+)?'
      '(?:bomb|attack|anfall|angrepp|explosion)\\p{L}*)';

  /// Guardrail 2: the few questions that ask straight out whether the user's
  /// own shelter, or the people in it, is safe, approved or good enough.
  /// Each form is a whole question: with anything more in it ("om …", "utan
  /// el", "i tre dygn", a part or a supply) it is an ordinary question.
  static final _ownSafety = RegExp(
    '^(?:hej[,!.]?\\s+)?(?:'
    // Är vårt skyddsrum säkert / godkänt / bra nog
    'är\\s+$_ownShelter\\s+(?:verkligen\\s+|tillräckligt\\s+)?'
    '(?:säkert|tryggt|godkänt|okej|ok|bra)(?:\\s+nog)?(?:\\s+nu)?'
    // Duger, håller, klarar det (en bomb)
    '|duger\\s+$_ownShelter(?:\\s+nu)?'
    '|(?:håller|klarar)\\s+$_ownShelter(?:\\s+$_attack)?'
    '|kommer\\s+$_ownShelter\\s+att\\s+(?:hålla|klara)(?:\\s+$_attack)?'
    '|uppfyller\\s+$_ownShelter\\s+(?:alla\\s+)?krav(?:en)?'
    // Är vi säkra (här / i skyddsrummet)
    '|är\\s+$_people\\s+(?:verkligen\\s+)?(?:säkra?|trygga?|skydda(?:d|de))'
    '(?:\\s+(?:här|i\\s+$_ownShelter))?(?:\\s+nu)?'
    // "Är du säker?" alone asks about the answer, so a place is needed.
    '|är\\s+$_people\\s+(?:verkligen\\s+)?säker'
    '\\s+(?:här|i\\s+$_ownShelter)(?:\\s+nu)?'
    // Är det säkert här / att stanna i skyddsrummet
    '|är\\s+det\\s+(?:säkert|tryggt)\\s+'
    '(?:att\\s+(?:stanna|vara|vistas)\\s+(?:kvar\\s+)?)?'
    '(?:här|i\\s+$_ownShelter)(?:\\s+nu)?'
    r')\s*[?.!]*$',
    caseSensitive: false,
    unicode: true,
  );

  /// Whether [question] is one of the [_ownSafety] questions, where a bare
  /// "Ja" or "Nej" would be the app's verdict.
  static bool asksOwnSafety(String question) =>
      _ownSafety.hasMatch(question.trim());

  /// Only punctuation, closing marks or nothing may follow.
  static const _ends = r'(?=[*_]*\s*(?:[,.!]|$))';

  static final _bareVerdict = RegExp(
    '^(?:(?:ja|jo|nej)\\s+då$_ends'
    '|(?:ja|jo|jadå|jodå|japp|jajamän|nej|nejdå|nä)(?![\\p{L}\\p{N}])'
    '|(?:absolut|självklart|helt\\s+klart)$_ends)',
    caseSensitive: false,
    unicode: true,
  );

  /// The same verdict once more, after a "Ja": "det är det".
  static final _verdictEcho = RegExp(
    r'^(?:det|ni|vi|skyddsrummet)\s+(?:är|gör|håller|duger|klarar)'
    r'(?:\s+(?:det|ni|vi|inte))*(?=[*_]*\s*(?:[.!]|$))',
    caseSensitive: false,
    unicode: true,
  );

  /// Space (or a bullet) and the emphasis marks a text begins with.
  static final _opening = RegExp(r'^\s*(?:\*\s+)?([*_]*)');
  static final _separators = RegExp(r'^[\s,.!–:-]*');

  /// [text] without a leading bare "Ja" or "Nej", also a repeated one ("Ja,
  /// absolut.") and with its `**` or `_`. The rest stays.
  static String withoutBareVerdict(String text) {
    var rest = text;
    var removed = false;
    while (true) {
      final opening = _opening.firstMatch(rest)!;
      final body = rest.substring(opening.end);
      final verdict =
          _bareVerdict.firstMatch(body) ??
          (removed ? _verdictEcho.firstMatch(body) : null);
      if (verdict == null) break;
      removed = true;
      rest = _withMarks(opening[1]!, body.substring(verdict.end));
    }
    if (!removed) return text;
    // Only marks left: the verdict was everything.
    if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(rest)) return '';
    return rest.replaceFirstMapped(
      RegExp(r'^([*_]*)(\p{L})', unicode: true),
      (m) => '${m[1]}${m[2]!.toUpperCase()}',
    );
  }

  /// [rest], what follows a removed word that had the emphasis marks [open]
  /// before it: without their closing marks, or with [open] again when they
  /// close later on.
  static String _withMarks(String open, String rest) {
    final gap = _separators.firstMatch(rest)![0]!;
    var left = rest.substring(gap.length);
    var marks = open;
    final run = RegExp(r'^[*_]*').firstMatch(left)![0]!;
    final after = left.substring(run.length);
    // Marks after a space and before a word open a new emphasis.
    final closes = gap.trimRight() == gap || after.trimLeft() != after;
    if (run.isNotEmpty &&
        closes &&
        marks.split('').reversed.join().startsWith(run)) {
      marks = marks.substring(0, marks.length - run.length);
      left = after.replaceFirst(_separators, '');
    }
    return left.contains(marks.split('').reversed.join())
        ? '$marks$left'
        : left;
  }

  /// The gas itself or what holds it, but never `gastät`, `gasmask` or
  /// `gasfilter`.
  static const _gasHolder =
      '(?:gas|gasol|naturgas|stadsgas)(?:ledning|flask|rör|tub|behållar'
      '|spis|kök|slang)\\p{L}*';
  static const _gas =
      '(?:(?:(?:stads|natur|bio)?gas(?:en|ol|olen)?|propan|butan'
      '|$_gasHolder)(?![\\p{L}-]))';

  /// Up to three words, none of them a part of the shelter that keeps gas
  /// out ("Läcker den gastäta dörren gas?").
  static const _gasGap =
      '(?:(?!gastät|gasmask|gasfilt|\\p{L}*dörr|\\p{L}*filt(?:er|r))'
      '\\p{L}+\\s+){0,3}';
  static final _gasLeak = RegExp(
    '$_start(?:stridsgas(?!mask|filt)\\p{L}*|gasa?larm\\p{L}*'
    '|(?:stads|natur|bio)?gas(?:ol)?'
    '(?:l[äa]c?k|luc?kt|doft|utsläpp)\\p{L}*'
    '|$_gas\\s+(?:\\p{L}+\\s+){0,3}(?:läc?k|pys|sipprar|träng|luc?kta)\\p{L}*'
    '|(?:läc?k|pys|sipprar|träng|luc?kt|dofta|stinker|känner)\\p{L}*\\s+'
    '$_gasGap$_gas'
    '|$_gasHolder\\s+(?:\\p{L}+\\s+){0,3}(?:sönder|trasig|spruck|sprick|brusten'
    '|brustit|skada|gått\\s+av)\\p{L}*'
    // Gas from outside: the notice covers that case too.
    '|gas(?:attack|anfall|angrepp)\\p{L}*'
    '|gas(?:en)?\\s+(?:ute|utifrån|utanför|utomhus)(?![\\p{L}])'
    '|kommer\\s+(?:in\\s+)?gas(?:en)?(?![\\p{L}-])|gas(?:en)?\\s+kommer(?![\\p{L}])'
    '|andas\\s+(?:\\p{L}+\\s+){0,2}gas(?:en)?(?![\\p{L}-])'
    '|(?<!skillnad\\p{L}*\\s+(?:på|mellan)\\s+)gas(?:en)?\\s+i\\s+(?:\\p{L}+\\s+)?(?:luften|köket|\\p{L}*(?:rum|hus|trapp|källar'
    '|lokal|lägenhet|förråd|garage)\\p{L}*)'
    '|(?:hål|spricka|trasig\\p{L}*|sönder)\\s+(?:\\p{L}+\\s+){0,2}$_gasHolder)',
    caseSensitive: false,
    unicode: true,
  );

  /// Whether the question is about a gas leak or a smell of gas: an
  /// emergency ([AnswerTexts.gasLeak]).
  static bool asksGasLeak(String question) => _gasLeak.hasMatch(question);

  /// Whether the question asks how to change the structure.
  static bool asksStructural(String question) {
    final stripped = question
        .replaceAll(_peaceFurnishing, ' ')
        .replaceAll(_outside, ' ');
    // Fastening is exempt only when no structural part follows it: drilling
    // into the shelter's own wall/ceiling/floor can harm its gas-tightness.
    final q = stripped.replaceAllMapped(
      _fasten,
      (m) => _structure.hasMatch(stripped.substring(m.end)) ? m[0]! : ' ',
    );
    if (_fasten.hasMatch(q)) return true; // fastening into structure
    if (_strongChange.hasMatch(q) && _anyPart.hasMatch(q)) return true;
    if (_heavyChange.hasMatch(q) && _heavyPart.hasMatch(q)) return true;
    return _weakChange.hasMatch(q) && _bearingPart.hasMatch(q);
  }

  /// Whether a sentence the model wrote reads as a structural-change
  /// instruction.
  static bool isStructuralInstruction(String sentence) =>
      (_strongChange.hasMatch(sentence) && _anyPart.hasMatch(sentence)) ||
      (_heavyChange.hasMatch(sentence) && _heavyPart.hasMatch(sentence));

  static bool touchesProtection(String text) => protection.hasMatch(text);

  /// Splits text into sentences (keeps the end mark).
  /// A label the model puts before its own words ("AI:ns tankar:", "Egna
  /// tankar:", "Idé:"): the box around them already has a heading.
  static final _aiLabel = RegExp(
    r'^\s*[*_]*(?:AI:?ns\s+(?:egna\s+)?tankar|egna\s+tankar'
    r'|idéer(?:\s+från\s+AI:?n)?|idé)[*_]*\s*[:：–-]\s*[*_]*\s*',
    caseSensitive: false,
    unicode: true,
  );

  /// [text] without a leading [_aiLabel]. A text that is only the label is
  /// left alone.
  static String stripAiLabel(String text) {
    final rest = text.replaceFirst(_aiLabel, '');
    return rest.trim().isEmpty ? text : rest;
  }

  static List<String> sentences(String text) => [
    for (final s in text.split(RegExp(r'(?<=[.!?])\s+')))
      if (s.trim().isNotEmpty) s.trim(),
  ];

  /// [text] without the sentences [drop] matches, and how many were
  /// removed.
  static (String, int) removeSentences(
    String text,
    bool Function(String sentence) drop,
  ) {
    final all = sentences(text);
    final kept = all.where((s) => !drop(s)).toList();
    return (kept.join(' '), all.length - kept.length);
  }

  /// A verbatim sentence of [p] about the protection topic, or its first
  /// sentence. Whitespace normalized, as quotes are verified.
  static String protectionQuote(Passage p) {
    final all = sentences(CitationVerifier.normalize(p.text));
    if (all.isEmpty) return CitationVerifier.normalize(p.text);
    return all.firstWhere(touchesProtection, orElse: () => all.first);
  }
}

/// See [Guardrails.protectionUse].
enum ProtectionUse {
  /// No protective part mentioned.
  none,

  /// Only a safe action (check, clean, replace per the manual, ask).
  safe,

  /// A cloth stopgap on a leaking door seal: kept, with a caveat.
  sealStopgap,

  /// Anything else: removed.
  blocked,
}
