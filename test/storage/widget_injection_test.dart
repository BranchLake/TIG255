import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/storage.dart';

/// Shows how a widget test injects an in-memory [ShelterDatabase]: open it,
/// pass it to the widget through its constructor, close it on tear-down.
/// (`ShelterDatabase.openDefault()` needs path_provider's platform channel
/// and is for the real app only.)
class _ProfileName extends StatelessWidget {
  const _ProfileName({required this.database});

  final ShelterDatabase database;

  @override
  Widget build(BuildContext context) => Text(
        database.profile.read().name ?? '-',
        textDirection: TextDirection.ltr,
      );
}

void main() {
  testWidgets('widget reads from an injected in-memory database',
      (tester) async {
    final db = ShelterDatabase.openInMemory();
    addTearDown(db.close);
    db.profile.save(const ShelterProfile(name: 'Storgatan 1', places: 80));

    await tester.pumpWidget(_ProfileName(database: db));

    expect(find.text('Storgatan 1'), findsOneWidget);
  });
}
