import 'package:material_ui/material_ui.dart';

import '../../ai/ai_mode_settings.dart';
import '../../ai/switching_analyzer.dart';
import '../../language.dart';
import '../state/app_scope.dart';
import '../state/model_status.dart';

/// The "AI-läge" picker, opened from the AI status chip and from *Mer*.
/// Four choices; the ones that can't be used now are greyed out with a
/// short reason.
class AiModePicker extends StatefulWidget {
  const AiModePicker({
    super.key,
    required this.settings,
    this.switching,
    this.model,
  });

  final AiModeSettings settings;

  /// The on-device model, to say why "AI på telefonen" can't be picked.
  final ModelStatusController? model;

  /// Checks the network and the engines. Null: no engine is wired in, so
  /// only "Automatiskt" and "Ingen AI" can be picked.
  final SwitchingAnalyzer? switching;

  static String get title => tr('AI-läge', 'AI mode');
  static String get checking => tr('Kontrollerar …', 'Checking …');
  static String get notDownloadedReason =>
      tr('Modellen är inte nedladdad', 'The model is not downloaded');
  static String get downloadingReason =>
      tr('Modellen laddas ner', 'The model is downloading');
  static String get checkingModelReason =>
      tr('Kontrollerar modellen …', 'Checking the model …');
  static String get unsupportedReason =>
      tr('Stöds inte på den här enheten', 'Not supported on this device');
  static String get unavailableReason =>
      tr('Inte tillgänglig just nu', 'Not available right now');

  /// The setting the chip and *Mer* share.
  static AiModeSettings settingsOf(AppScope scope) =>
      scope.switching?.settings ?? AiModeSettings.instance;

  /// Opens the picker as a dialog. The choice is applied and saved at once.
  static Future<void> show(BuildContext context) {
    final scope = AppScope.of(context);
    return showDialog<void>(
      context: context,
      builder: (_) =>
          AiModePicker(
            settings: settingsOf(scope),
            switching: scope.switching,
            model: scope.model,
          ),
    );
  }

  /// A reason from the model state, when the model isn't ready.
  static String? modelReason(ModelPhase phase) => switch (phase) {
    ModelPhase.notInstalled || ModelPhase.failed => notDownloadedReason,
    ModelPhase.downloading => downloadingReason,
    ModelPhase.checking => checkingModelReason,
    ModelPhase.unsupported => unsupportedReason,
    ModelPhase.installed => null,
  };

  @override
  State<AiModePicker> createState() => _AiModePickerState();
}

/// Material's dialog side padding (SimpleDialog's default title inset). The
/// radio in each option row (16 dp tile padding plus the radio's own inset)
/// lines up with it.
const double _inset = 24;

class _AiModePickerState extends State<AiModePicker> {
  Map<AiModePreference, String?>? _reasons;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final switching = widget.switching;
    String? online;
    String? onDevice;
    if (switching == null) {
      online = AiModePicker.unavailableReason;
      onDevice = AiModePicker.unavailableReason;
    } else {
      try {
        final b = await switching.blockers();
        online = b.online;
        onDevice = b.onDevice;
      } catch (_) {
        online = AiModePicker.unavailableReason;
        onDevice = AiModePicker.unavailableReason;
      }
    }
    if (!mounted) return;
    // Say why the phone's AI is unavailable in terms of the model.
    final phase = widget.model?.value.phase;
    if (onDevice != null && phase != null) {
      onDevice = AiModePicker.modelReason(phase) ?? onDevice;
    }
    setState(() {
      _reasons = {
        AiModePreference.auto: null,
        AiModePreference.onlineOnly: online,
        AiModePreference.onDeviceOnly: onDevice,
        AiModePreference.none: null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final reasons = _reasons;
    return SimpleDialog(
      // SimpleDialog shrinks its title padding as the text grows (to a third
      // at 2.0), but the list tiles keep theirs, so the title would drift
      // left of the radio column. Keep the side inset fixed instead; only the
      // top inset still scales with the dialog.
      titlePadding: const EdgeInsets.only(top: _inset),
      title: Padding(
        padding: EdgeInsets.symmetric(horizontal: _inset),
        child: Text(AiModePicker.title),
      ),
      children: [
        if (reasons == null)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: _inset, vertical: 16),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 16),
                Expanded(child: Text(AiModePicker.checking)),
              ],
            ),
          )
        else
          RadioGroup<AiModePreference>(
            groupValue: widget.settings.preference.value,
            onChanged: (p) {
              if (p == null || reasons[p] != null) return;
              widget.settings.select(p);
              Navigator.of(context).pop();
            },
            child: Column(
              children: [
                for (final p in AiModePreference.values)
                  RadioListTile<AiModePreference>(
                    value: p,
                    enabled: reasons[p] == null,
                    title: Text(p.label),
                    subtitle: reasons[p] == null ? null : Text(reasons[p]!),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
