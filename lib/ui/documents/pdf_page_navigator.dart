import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import 'pdf_pager.dart';

/// `Sida 3 av 120`.
String pageIndicatorLabel(int page, int? total) =>
    total == null
        ? tr('Sida $page', 'Page $page')
        : tr('Sida $page av $total', 'Page $page of $total');

/// Why [input] is not a page of a [pageCount]-page document, or null when
/// it is one.
String? pageInputError(String input, int pageCount) {
  final text = input.trim();
  if (text.isEmpty) {
    return tr('Skriv ett sidnummer.', 'Enter a page number.');
  }
  final page = int.tryParse(text);
  if (page == null) {
    return tr('Skriv sidnumret med siffror.', 'Write the page number in digits.');
  }
  if (page < 1 || page > pageCount) {
    return tr('Välj en sida mellan 1 och $pageCount.',
        'Choose a page between 1 and $pageCount.');
  }
  return null;
}

/// Asks for a page number, 1 to [pageCount]. Returns it, or null when the
/// user cancels.
Future<int?> showGoToPageDialog(
  BuildContext context, {
  required int page,
  required int pageCount,
}) =>
    showDialog<int>(
      context: context,
      builder: (_) => GoToPageDialog(page: page, pageCount: pageCount),
    );

/// "Gå till sida": a number field with "Avbryt" and "Gå".
class GoToPageDialog extends StatefulWidget {
  const GoToPageDialog({super.key, required this.page, required this.pageCount});

  /// The page in view now, shown as the hint.
  final int page;
  final int pageCount;

  @override
  State<GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<GoToPageDialog> {
  final _field = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _go() {
    final error = pageInputError(_field.text, widget.pageCount);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(int.parse(_field.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    // The theme makes buttons full width; in a dialog they sit side by
    // side, still with a 48 dp tap target (as in the guide's reset dialog).
    const compact = Size(64, 48);
    return AlertDialog(
      title: Text(tr('Gå till sida', 'Go to page')),
      content: TextField(
        key: const ValueKey('go-to-page-field'),
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.go,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _go(),
        decoration: InputDecoration(
          labelText: tr('Sidnummer', 'Page number'),
          hintText: '${widget.page}',
          helperText: tr('Sida 1–${widget.pageCount}', 'Page 1–${widget.pageCount}'),
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: compact),
          child: Text(tr('Avbryt', 'Cancel')),
        ),
        FilledButton(
          key: const ValueKey('go-to-page-go'),
          onPressed: _go,
          style: FilledButton.styleFrom(minimumSize: compact),
          child: Text(tr('Gå', 'Go')),
        ),
      ],
    );
  }
}

/// The reader's bottom bar: first page, the page button ("Sida 12 av 180",
/// tap to go to a page) and last page. Follows [pager] as the user scrolls.
class PdfPageBar extends StatelessWidget {
  const PdfPageBar({super.key, required this.pager});

  final PdfPager pager;

  Future<void> _goTo(BuildContext context, int count) async {
    final page =
        await showGoToPageDialog(context, page: pager.page, pageCount: count);
    if (page != null) pager.jumpToPage(page);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListenableBuilder(
            listenable: pager.changes,
            builder: (context, _) {
              final count = pager.pageCount;
              final page = pager.page;
              final label = pageIndicatorLabel(page, count);
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    key: const ValueKey('first-page'),
                    tooltip: tr('Första sidan', 'First page'),
                    icon: const Icon(Icons.first_page),
                    onPressed: count == null || page <= 1
                        ? null
                        : () => pager.jumpToPage(1),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Semantics(
                      button: true,
                      label: count == null
                          ? label
                          : tr('$label. Gå till sida', '$label. Go to page'),
                      excludeSemantics: true,
                      onTap: count == null ? null : () => _goTo(context, count),
                      child: Tooltip(
                        message: tr('Gå till sida', 'Go to page'),
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('page-button'),
                          onPressed:
                              count == null ? null : () => _goTo(context, count),
                          icon: const Icon(Icons.find_in_page_outlined),
                          label: Text(
                            label,
                            key: const ValueKey('page-indicator'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const ValueKey('last-page'),
                    tooltip: tr('Sista sidan', 'Last page'),
                    icon: const Icon(Icons.last_page),
                    onPressed: count == null || page >= count
                        ? null
                        : () => pager.jumpToPage(count),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
