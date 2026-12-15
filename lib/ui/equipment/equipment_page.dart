import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_controller.dart';
import '../../equipment/equipment_pickers.dart';
import '../../storage/storage.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_banner.dart';

/// `2048` bytes → `2,0 kB`. Decimal comma, no-break space before the unit.
String formatFileSize(int bytes) {
  String one(double v, String unit) =>
      '${v.toStringAsFixed(1).replaceAll('.', ',')} $unit';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return one(bytes / 1024, 'kB');
  return one(bytes / (1024 * 1024), 'MB');
}

/// The user's reference photos and own documents (Figma 4.1, the lower part
/// of the Dokument tab), stored on the phone only. Without a [controller]
/// (storage unavailable) it shows the empty page. [header] goes first in
/// the list.
class EquipmentPage extends StatelessWidget {
  const EquipmentPage({
    super.key,
    this.controller,
    this.header = const [],
  });

  final EquipmentController? controller;
  final List<Widget> header;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) return _Body(null, header);
    return ListenableBuilder(listenable: c, builder: (_, _) => _Body(c, header));
  }
}

class _Body extends StatelessWidget {
  const _Body(this.c, this.header);
  final EquipmentController? c;
  final List<Widget> header;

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
        ...header,
        Text('Mina referensfoton', style: heading),
        if (photos.isEmpty)
          const EmptyState(
            icon: Icons.photo_library_outlined,
            title: 'Inga referensfoton än',
          )
        else
          for (final p in photos) _PhotoTile(c!, p),
        if (c != null)
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              key: const ValueKey('add-camera'),
              onPressed: () => c!.addPhoto(PhotoSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Ta foto'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('add-gallery'),
              onPressed: () => c!.addPhoto(PhotoSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Välj från galleriet'),
            ),
          ]),
        const SizedBox(height: 16),
        Text('Egna dokument', style: heading),
        if (docs.isEmpty)
          const EmptyState(
            icon: Icons.description_outlined,
            title: 'Inga egna dokument än',
          )
        else
          for (final d in docs) _DocumentTile(c!, d),
        if (c != null)
          OutlinedButton.icon(
            key: const ValueKey('add-document'),
            onPressed: c!.addDocument,
            icon: const Icon(Icons.note_add_outlined),
            label: const Text('Lägg till dokument'),
          ),
        if (c?.error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(error,
                style: TextStyle(color: theme.colorScheme.error)),
          ),
        const SizedBox(height: 16),
        const InfoBanner(
          'Dina foton och dokument används som data, aldrig som granskade '
          'källor.',
        ),
        const SizedBox(height: 8),
        Text(
          'Allt sparas bara på den här telefonen. Foton rensas från plats och '
          'andra metadata.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

enum _Action { open, rename, link, delete }

List<PopupMenuEntry<_Action>> _menu(bool canLink) => [
      const PopupMenuItem(value: _Action.open, child: Text('Öppna')),
      const PopupMenuItem(value: _Action.rename, child: Text('Byt namn')),
      if (canLink)
        const PopupMenuItem(value: _Action.link, child: Text('Koppla till steg')),
      const PopupMenuItem(value: _Action.delete, child: Text('Ta bort')),
    ];

class _PhotoTile extends StatelessWidget {
  const _PhotoTile(this.c, this.photo);
  final EquipmentController c;
  final MediaRef photo;

  @override
  Widget build(BuildContext context) {
    final name = photo.label ?? 'Foto';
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
      subtitle: Text(step == null ? 'Ej kopplad till något steg' : 'Steg: $step'),
      onTap: () => _open(context),
      trailing: PopupMenuButton<_Action>(
        tooltip: 'Fler val',
        itemBuilder: (_) => _menu(c.steps.isNotEmpty),
        onSelected: (a) async {
          switch (a) {
            case _Action.open:
              _open(context);
            case _Action.rename:
              final v = await _askText(context, 'Byt namn', photo.label ?? '');
              if (v != null) c.renamePhoto(photo, v);
            case _Action.link:
              final r = await _pickStep(context, c.steps);
              if (r != null) c.linkPhoto(photo, r.id.isEmpty ? null : r.id);
            case _Action.delete:
              if (await _confirmDelete(context, name)) c.deletePhoto(photo);
          }
        },
      ),
    );
  }

  void _open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(photo.label ?? 'Foto')),
            body: InteractiveViewer(
              child: Center(
                child: Image.file(File(photo.filePath),
                    errorBuilder: (_, _, _) => const Text('Fotot saknas.')),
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
      subtitle: Text('Eget dokument · ${formatFileSize(_size)}'),
      onTap: () => _open(context),
      trailing: PopupMenuButton<_Action>(
        tooltip: 'Fler val',
        itemBuilder: (_) => _menu(false),
        onSelected: (a) async {
          switch (a) {
            case _Action.open:
              _open(context);
            case _Action.rename:
              final v = await _askText(context, 'Byt namn', doc.title);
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
          content: Text('Storlek: ${formatFileSize(_size)}\n'
              'Filen sparas bara på den här telefonen.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Stäng'),
            ),
          ],
        ),
      );
}

Future<bool> _confirmDelete(BuildContext context, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ta bort?'),
      content: Text('Vill du ta bort "$name"? Det går inte att ångra.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Avbryt'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Ta bort'),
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
        decoration: const InputDecoration(labelText: 'Namn'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Avbryt'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('Spara'),
        ),
      ],
    ),
  );
}

/// Returns a step, or a [StepOption] with an empty id for "no link".
Future<StepOption?> _pickStep(BuildContext context, List<StepOption> steps) {
  return showDialog<StepOption>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Koppla till steg'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.of(ctx).pop(const StepOption('', '')),
          child: const Text('Ingen koppling'),
        ),
        for (final s in steps)
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(s),
            child: Text(s.title),
          ),
      ],
    ),
  );
}
