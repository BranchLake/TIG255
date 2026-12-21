import 'package:flutter/foundation.dart';
import 'package:shelter/ui/scan/scan_view_state.dart';

/// A [ScanController] for tests and screenshots: it shows whatever state it
/// is given and records the actions the page calls.
class FakeScanController implements ScanController {
  FakeScanController([ScanViewState initial = const ScanViewState()])
      : _state = ValueNotifier(initial);

  final ValueNotifier<ScanViewState> _state;

  /// The actions called, in order: 'requestPermission', 'start', ...
  final calls = <String>[];
  bool disposed = false;

  @override
  ValueListenable<ScanViewState> get state => _state;

  /// Shows [value].
  set value(ScanViewState value) => _state.value = value;
  ScanViewState get value => _state.value;

  @override
  Future<void> requestPermission() async => calls.add('requestPermission');

  @override
  Future<void> installModel() async => calls.add('installModel');

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> stop() async => calls.add('stop');

  /// Flips [ScanViewState.torchOn], as a real controller would.
  @override
  Future<void> toggleTorch() async {
    calls.add('toggleTorch');
    _state.value = _state.value.copyWith(torchOn: !_state.value.torchOn);
  }

  @override
  void dispose() => disposed = true;
}

/// A scanning state with three guesses, coverage and a hint.
ScanViewState sampleScanning({
  bool checking = true,
  bool torchOn = false,
  List<ScanGuess>? top3,
}) =>
    ScanViewState(
      phase: ScanPhase.scanning,
      checking: checking,
      torchOn: torchOn,
      coaching: 'Visa filtret och luftintaget',
      top3: top3 ??
          const [
            ScanGuess(itemName: 'Skyddsdörr', percent: 78),
            ScanGuess(itemName: 'Ventilationsaggregat', percent: 64),
            ScanGuess(itemName: 'Gastät dörr', percent: 51),
          ],
      coverage: const [
        ScanCoverageItem(itemName: 'Skyddsdörr', found: true),
        ScanCoverageItem(itemName: 'Ventilationsaggregat', found: true),
        ScanCoverageItem(itemName: 'Filter', found: false),
        ScanCoverageItem(itemName: 'Luftintag', found: false),
        ScanCoverageItem(itemName: 'Övertrycksventil', found: false),
      ],
    );
