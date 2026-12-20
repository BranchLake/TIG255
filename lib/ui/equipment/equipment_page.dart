import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_controller.dart';
import '../../equipment/equipment_pickers.dart';
import '../../language.dart';
import '../../storage/storage.dart';
import '../scan/scan_session_controller.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_banner.dart';
import 'step_link_picker.dart';

/// `2048` bytes → `2,0 kB` (English: `2.0 kB`). Decimal comma in Swedish, no-break space before the unit.
String formatFileSize(int bytes) {
  String one(double v, String unit) =>
      '${isEnglish ? v.toStringAsFixed(1) : v.toStringAsFixed(1).replaceAll('.', ',')} $unit';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return one(bytes / 1024, 'kB');
  return one(bytes / (1024 * 1024), 'MB');
}

/// The user's reference photos and own documents (Figma 4.1, the lower part
/// of the Dokument tab), stored on the phone only. Without a [controller]
/// (storage unavailable) it shows the empty page.
class EquipmentPage extends StatelessWidget {
  const EquipmentPage({super.key, this.controller});

  final EquipmentController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) return _Body(null);
    return ListenableBuilder(listenable: c, builder: (_, _) => _Body(c));
  }
}

class _Body extends StatelessWidget {
  const _Body(this.c);
  final EquipmentController? c;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading =
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    final photos = c?.photos ?? const <MediaRef>[];
    final docs = c?.documents ?? const <UserDocument>[];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('Mina referensfoton', 'My reference photos'), style: heading),
        if (photos.isEmpty)
          EmptyState(
            icon: Icons.photo_library_outlined,
            title: tr('Inga referensfoton än', 'No reference photos yet'),
          )
        else
          for (final p in photos) _PhotoTile(c!, p),
        if (c != null)
          Wrap(spacing: buttonSpacing, runSpacing: buttonSpacing, children: [
            OutlinedButton.icon(
              key: const ValueKey('add-camera'),
              onPressed: () => c!.addPhoto(PhotoSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(tr('Ta foto', 'Take photo')),
            ),
            OutlinedButton.icon(
              key: const ValueKey('add-gallery'),
              onPressed: () => c!.addPhoto(PhotoSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr('Välj från galleriet', 'Choose from the gallery')),
            ),
            OutlinedButton.icon(
              key: const ValueKey('add-scan'),
              onPressed: () => openScanPage(context, equipment: c),
              icon: const Icon(Icons.videocam_outlined),
              label: Text(tr('Skanna', 'Scan')),
            ),
          ]),
        const SizedBox(height: 16),
        Text(tr('Egna dokument', 'Own documents'), style: heading),
        if (docs.isEmpty)
          EmptyState(
            icon: Icons.description_outlined,
            title: tr('Inga egna dokument än', 'No own documents yet'),
          )
        else
          for (final d in docs) _DocumentTile(c!, d),
        if (c != null)
          OutlinedButton.icon(
            key: const ValueKey('add-document'),
            onPressed: c!.addDocument,
            icon: const Icon(Icons.note_add_outlined),
            label: Text(tr('Lägg till dokument', 'Add document')),
          ),
        if (c?.error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(error,
                style: TextStyle(color: theme.colorScheme.error)),
          ),
        const SizedBox(height: 16),
        InfoBanner(
          tr(
            'Dina foton och dokument används som data, aldrig som granskade '
                'källor.',
            'Your photos and documents are used as data, never as reviewed '
                'sources.',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            'Allt sparas bara på den här telefonen. Foton rensas från plats '
                'och andra metadata.',
            'Everything is saved only on this phone. Photos are cleaned of '
                'location and other metadata.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

enum _Action { open, rename, link, delete }

/// The item menu: an icon per entry, and "Ta bort" in the error colour
/// below a line, apart from the harmless actions.
List<PopupMenuEntry<_Action>> _menu(BuildContext context, bool canLink) {
  final error = Theme.of(context).colorScheme.error;
  PopupMenuItem<_Action> item(_Action value, IconData icon, String label,
          {Color? color}) =>
      PopupMenuItem(
        key: ValueKey('menu-${value.name}'),
        value: value,
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 16),
            Flexible(child: Text(label, style: TextStyle(color: color))),
          ],
        ),
      );
  return [
    item(_Action.open, Icons.open_in_new, tr('Öppna', 'Open')),
    item(_Action.rename, Icons.edit_outlined, tr('Byt namn', 'Rename')),
    if (canLink)
      item(_Action.link, Icons.link, tr('Koppla till steg', 'Link to step')),
    const PopupMenuDivider(),
    item(_Action.delete, Icons.delete_outline, tr('Ta bort', 'Delete'),
        color: error),
  ];
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile(this.c, this.photo);
  final EquipmentController c;
  final MediaRef photo;

  @override
  Widget build(BuildContext context) {
    final name = photo.label ?? tr('Foto', 'Photo');
    final step = c.stepTitle(photo.stepId);
    return ListTile(
      key: ValueKey('photo-${photo.id}'),
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 56,
          height: 56,
          child: Image.file(File(photo.filePath),
              fit: BoxFit.cover,
              cacheWidth: 168,
              errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
        ),
      ),
      title: Text(name),
      subtitle: Text(step == null
          ? tr('Ej kopplad till något steg', 'Not linked to any step')
          : tr('Steg: $step', 'Step: $step')),
      onTap: () => _open(context),
      trailing: PopupMenuButton<_Action>(
        tooltip: tr('Fler val', 'More options'),
        itemBuilder: (ctx) => _menu(ctx, c.steps.isNotEmpty),
        onSelected: (a) async {
          switch (a) {
            case _Action.open:
              _open(context);
            case _Action.rename:
              final v = await _askText(
                  context, tr('Byt namn', 'Rename'), photo.label ?? '');
              if (v != null) c.renamePhoto(photo, v);
            case _Action.link:
              await _link(context);
            case _Action.delete:
              if (await _confirmDelete(context, name)) c.deletePhoto(photo);
          }
        },
      ),
    );
  }

  /// Opens the step picker, links the photo and confirms with a SnackBar.
  Future<void> _link(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final r = await showStepLinkPicker(context,
        steps: c.steps, currentStepId: photo.stepId);
    if (r == null) return;
    final stepId = r.id.isEmpty ? null : r.id;
    c.linkPhoto(photo, stepId);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(stepId == null
            ? tr('Kopplingen togs bort', 'Link removed')
            : tr('Kopplad till: ${r.title}', 'Linked to: ${r.title}')),
      ));
  }

  void _open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(photo.label ?? tr('Foto', 'Photo'))),
            body: InteractiveViewer(
              child: Center(
                child: Image.file(File(photo.filePath),
                    errorBuilder: (_, _, _) => Text(tr('Fotot saknas.', 'The photo is missing.'))),
              ),
            ),
          ),
        ),
      );
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile(this.c, this.doc);
  final EquipmentController c;
  final UserDocument doc;

  int get _size {
    try {
      return File(doc.filePath).lengthSync();
    } catch (_) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: ValueKey('doc-${doc.id}'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.description_outlined),
      title: Text(doc.title),
      subtitle: Text(
          '${tr('Eget dokument', 'Own document')} · ${formatFileSize(_size)}'),
      onTap: () => _open(context),
      trailing: PopupMenuButton<_Action>(
        tooltip: tr('Fler val', 'More options'),
        itemBuilder: (ctx) => _menu(ctx, false),
        onSelected: (a) async {
          switch (a) {
            case _Action.open:
              _open(context);
            case _Action.rename:
              final v = await _askText(context, tr('Byt namn', 'Rename'), doc.title);
              if (v != null) c.renameDocument(doc, v);
            case _Action.link:
              break;
            case _Action.delete:
              if (await _confirmDelete(context, doc.title)) {
                c.deleteDocument(doc);
              }
          }
        },
      ),
    );
  }

  void _open(BuildContext context) => showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(doc.title),
          content: Text(tr(
              'Storlek: ${formatFileSize(_size)}\n'
                  'Filen sparas bara på den här telefonen.',
              'Size: ${formatFileSize(_size)}\n'
                  'The file is saved only on this phone.')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('Stäng', 'Close')),
            ),
          ],
        ),
      );
}

Future<bool> _confirmDelete(BuildContext context, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Ta bort?', 'Delete?')),
      content: Text(tr('Vill du ta bort "$name"? Det går inte att ångra.',
          'Do you want to delete "$name"? This cannot be undone.')),
      // The theme makes the buttons full width, so they stack.
      actionsOverflowButtonSpacing: buttonSpacing,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(tr('Avbryt', 'Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('Ta bort', 'Delete')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> _askText(BuildContext context, String title, String initial) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: tr('Namn', 'Name')),
      ),
      // The theme makes the buttons full width, so they stack.
      actionsOverflowButtonSpacing: buttonSpacing,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(tr('Avbryt', 'Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: Text(tr('Spara', 'Save')),
        ),
      ],
    ),
  );
}
