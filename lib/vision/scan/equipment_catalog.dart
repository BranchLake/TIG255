import '../../language.dart';

/// A kind of shelter equipment that the scan can recognise, because the
/// library has pictures of it.
class ScanItem {
  const ScanItem({
    required this.id,
    required this.svName,
    required this.enName,
    required this.sectionIds,
    this.stepIds = const [],
  });

  /// Stable id, e.g. `skyddsdorr`.
  final String id;

  /// The Swedish name (for the AI and for saved file labels).
  final String svName;
  final String enName;

  /// The library sections whose figures show this item. A frame's score
  /// for the item is its best match among the figures of these sections.
  final List<String> sectionIds;

  /// The guide steps the item belongs to: the steps whose `sourceIds` cite
  /// one of [sectionIds], plus, for the sections no step cites, the step
  /// that sets the item up. Empty when no step covers it.
  final List<String> stepIds;

  /// The name shown to the user, in the app's language.
  String get name => tr(svName, enName);

  @override
  String toString() => 'ScanItem($id)';
}

/// The equipment the scan looks for, built from the figure sections of the
/// bundled library (SK16 4:14:xx, the MCFU equipment pages and MCF0197).
/// Every section with figures is either here or in
/// [excludedFigureSections]; a test checks both lists against the library.
const equipmentCatalog = <ScanItem>[
  ScanItem(
    id: 'skyddsdorr',
    svName: 'Skyddsrumsdörr',
    enName: 'Shelter door',
    sectionIds: [
      'SK16:4:14:03',
      'MCFU:skyddsrumsdorr-typ-1-s7-askr-byggda-mellan-1945-1961',
      'MCFU:skyddsrumsdorr-typ-2-nskr-tb74-tb78-byggda-mellan-1961-1992',
      'MCFU:skyddsrumsdorr-typ-3-sr-byggda-1992-och-framat',
      'MCFU:pardorr-med-mittpost',
      'MCFU:inbyggda-skyddsrumsdorrar',
    ],
    stepIds: [
      'sr15.dorrar.ta-fram',
      'sr15.dorrar.losa-delar',
      'sr15.dorrar.splitterskydd',
    ],
  ),
  ScanItem(
    id: 'tatningslister',
    svName: 'Tätningslister och tröskel',
    enName: 'Sealing strips and threshold',
    sectionIds: [
      'MCFU:tatningslister',
      'MCFU:fast-troskel',
      'MCFU:monterbar-troskel',
    ],
    stepIds: ['sr15.dorrar.losa-delar'],
  ),
  ScanItem(
    id: 'gastat-dorr',
    svName: 'Gastät dörr',
    enName: 'Gas-tight door',
    sectionIds: ['SK16:4:14:04', 'MCFU:gastat-dorr'],
    // MCFU: a gas-tight door is there when the air lock is fixed.
    stepIds: ['sr15.luftsluss'],
  ),
  ScanItem(
    id: 'luftsluss',
    svName: 'Luftsluss',
    enName: 'Air lock',
    sectionIds: [
      'SK16:4:14:02',
      'MCFU:fast-luftsluss',
      'MCFU:monterbar-luftsluss',
    ],
    stepIds: ['sr15.luftsluss'],
  ),
  ScanItem(
    id: 'luckor',
    svName: 'Skyddslucka eller gastät lucka',
    enName: 'Blast hatch or gas-tight hatch',
    sectionIds: ['SK16:4:14:06', 'SK16:4:14:07'],
  ),
  ScanItem(
    id: 'vaggelement',
    svName: 'Skjutbart väggelement',
    enName: 'Sliding wall element',
    sectionIds: ['SK16:4:14:10'],
  ),
  ScanItem(
    id: 'reservutgang',
    svName: 'Reservutgång',
    enName: 'Emergency exit',
    sectionIds: ['SK16:4:14:08', 'MCFU:reservutgang'],
    stepIds: ['sr15.reservutgang'],
  ),
  ScanItem(
    id: 'pelare',
    svName: 'Monterbar pelare',
    enName: 'Removable column',
    sectionIds: ['SK16:4:14:11', 'MCFU:monterbara-pelare'],
    stepIds: ['sr15.pelare'],
  ),
  ScanItem(
    id: 'ventilationsaggregat',
    svName: 'Ventilationsaggregat',
    enName: 'Ventilation unit',
    sectionIds: ['SK16:4:14:13', 'MCFU:ventilationsaggregat'],
    stepIds: ['sr15.ventilation.aggregat'],
  ),
  ScanItem(
    id: 'filter',
    svName: 'Skyddsfilter',
    enName: 'Protective filter',
    sectionIds: [
      'MCFU:fag-filter',
      'MCFU:gas-och-dimfilter',
      'MCFU:sandfilter',
    ],
    // "Montera ventilationsaggregatet och skyddsfiltret".
    stepIds: ['sr15.ventilation.aggregat'],
  ),
  ScanItem(
    id: 'ventilationskanal',
    svName: 'Tilluftskanal eller frånluftskanal',
    enName: 'Supply or exhaust air duct',
    sectionIds: ['MCFU:tilluftskanal', 'MCFU:franluftskanal'],
    stepIds: ['sr15.ventilation.tilluftskanal'],
  ),
  ScanItem(
    id: 'skyddsplat',
    svName: 'Genomföring med skyddsplåt',
    enName: 'Duct opening with protective plate',
    sectionIds: ['SK16:4:14:09', 'MCFU:genomforing-med-skyddsplat'],
    stepIds: ['sr15.ventilation.skyddsplatar'],
  ),
  ScanItem(
    id: 'overtrycksventil',
    svName: 'Övertrycksventil',
    enName: 'Overpressure valve',
    sectionIds: [
      'SK16:4:14:05',
      'MCFU:fast-overtrycksventil',
      'MCFU:automatisk-overtrycksventil',
    ],
  ),
  ScanItem(
    id: 'overtrycksmatare',
    svName: 'Övertrycksmätare',
    enName: 'Overpressure gauge',
    sectionIds: ['SK16:4:14:15', 'MCFU:overtrycksmatare'],
    stepIds: ['sr15.ventilation.overtrycksmatare'],
  ),
  ScanItem(
    id: 'luftintag',
    svName: 'Luftintag',
    enName: 'Air intake',
    sectionIds: ['SK16:4:14:22', 'MCFU:uteluftskanal'],
  ),
  ScanItem(
    id: 'stotvagsventil',
    svName: 'Stötvågsventil',
    enName: 'Blast valve',
    sectionIds: [
      'MCFU:stotvagsventil',
      'MCFU:manuell-stotvagsventil',
      'MCFU:automatisk-stotvagsventil',
    ],
  ),
  ScanItem(
    id: 'golvbrunn',
    svName: 'Golvbrunn och avlopp',
    enName: 'Floor drain and drainage',
    sectionIds: ['SK16:4:14:18', 'MCFU:tappstalle-och-golvbrunn'],
    stepIds: ['sr15.golvbrunn'],
  ),
  ScanItem(
    id: 'toalett',
    svName: 'Toalettutrymme',
    enName: 'Toilet space',
    sectionIds: ['MCFU:toalettutrymme'],
    stepIds: ['sr15.toalettutrymmen'],
  ),
  ScanItem(
    id: 'vattenkarl',
    svName: 'Vattenkärl',
    enName: 'Water container',
    sectionIds: ['MCFU:vattenkarl'],
    stepIds: ['sr15.vattenkarl'],
  ),
  ScanItem(
    id: 'verktyg',
    svName: 'Verktyg',
    enName: 'Tools',
    sectionIds: ['MCFU:verktyg'],
    // "Ta bort fredsinredningen med skyddsrummets verktyg".
    stepIds: ['sr15.fredsinredning'],
  ),
  ScanItem(
    id: 'forrad',
    svName: 'Skyddsrumsförråd',
    enName: 'Shelter storage',
    sectionIds: ['MCFU:skyddsrumsforrad', 'MCF0197:forvaring'],
    // Cites SK16 4:14:25 "Utrustning i skyddsrumsförrådet".
    stepIds: ['sr15.ovrig-utrustning'],
  ),
  ScanItem(
    id: 'skyltning',
    svName: 'Skyddsrumsskylt',
    enName: 'Shelter sign',
    sectionIds: ['MCFU:skyltning', 'MCF0197:skyltning'],
  ),
];

/// Figure sections the scan leaves out, and why. Every SR15 figure is a
/// construction, reinforcement or planning drawing (23 figures), which a
/// camera frame never resembles and the user must not act on.
const excludedFigureSections = <String, String>{
  'SR15:*': 'construction, reinforcement and planning drawings',
  'SK16:4:14:17': 'pipes through the shelter: a building installation',
  'MCFU:fanganordning': 'brackets for lights and radiators',
  'MCF0197:underhall': 'general picture of maintenance',
  'OKK:luftangrepp': 'general brochure picture',
  'OKK:skyddsrum': 'general brochure picture',
};

/// Whether figures of [sectionId] are left out of the scan.
bool isExcludedFigureSection(String sectionId) =>
    excludedFigureSections.containsKey(sectionId) ||
    excludedFigureSections.keys.any(
        (k) => k.endsWith('*') && sectionId.startsWith(k.substring(0, k.length - 1)));

/// The catalog items by library section.
Map<String, ScanItem> itemsBySection(List<ScanItem> catalog) => {
      for (final item in catalog)
        for (final s in item.sectionIds) s: item,
    };
