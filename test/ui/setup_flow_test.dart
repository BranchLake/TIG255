import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/setup/profile_form.dart';

import 'fake_model_installer.dart';
import 'test_app.dart';

Finder _button(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<ButtonStyleButton>(_button(label)).onPressed != null;

void main() {
  group('Steg 1: Ladda ner AI-modellen', () {
    testWidgets('shows the real size with a decimal comma', (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(),
          installer: FakeModelInstaller(downloadSizeGb: 2.58));

      expect(find.textContaining('ungefär 2,6\u00A0GB, så använd wifi'),
          findsOneWidget);
      expect(find.textContaining('1,5 GB'), findsNothing);
      expect(
          find.text('Guiden med steg, bockar och källor fungerar fullt ut '
              'även utan AI.'),
          findsOneWidget);
      expect(_enabled(tester, 'Ladda ner nu'), isTrue);
    });

    testWidgets('shows progress while downloading', (tester) async {
      final installer = FakeModelInstaller(progressSteps: [45], hang: true);
      await pumpShelterApp(tester,
          database: openTestDatabase(), installer: installer);

      await tester.tap(_button('Ladda ner nu'));
      await tester.pump();

      expect(installer.installCalls, 1);
      expect(find.text('Nedladdning 45\u00A0%'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value,
        0.45,
      );
      expect(_enabled(tester, 'Laddar ner …'), isFalse);
      expect(_enabled(tester, 'Hoppa över'), isTrue);
    });

    testWidgets('after the download: AI på telefonen and Fortsätt',
        (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(),
          installer: FakeModelInstaller(progressSteps: [50, 100]));

      expect(find.text('Ingen AI'), findsOneWidget);
      await tester.tap(_button('Ladda ner nu'));
      await tester.pumpAndSettle();

      expect(find.text('Modellen är nedladdad'), findsOneWidget);
      expect(find.text('AI på telefonen'), findsOneWidget);
      expect(find.text('Hoppa över'), findsNothing);

      await tester.tap(_button('Fortsätt'));
      await tester.pumpAndSettle();
      expect(find.text('Steg 2 av 3'), findsOneWidget);
    });

    testWidgets('a failed download shows a Swedish error and allows skip',
        (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(),
          installer: FakeModelInstaller(failWith: Exception('network')));

      await tester.tap(_button('Ladda ner nu'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Ingen internetanslutning'), findsOneWidget);
      expect(_enabled(tester, 'Försök igen'), isTrue);
      expect(find.text('Ingen AI'), findsOneWidget);

      await tester.tap(_button('Hoppa över'));
      await tester.pumpAndSettle();
      expect(find.text('Steg 2 av 3'), findsOneWidget);
    });

    testWidgets('unsupported device: message, no download, skip works',
        (tester) async {
      final installer = FakeModelInstaller(isSupportedHere: false);
      await pumpShelterApp(tester,
          database: openTestDatabase(), installer: installer);

      expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
      expect(find.text('Ladda ner nu'), findsNothing);
      expect(find.text('Välj modellfil på telefonen'), findsNothing);
      expect(find.text('Ingen AI'), findsOneWidget);

      await tester.tap(_button('Hoppa över'));
      await tester.pumpAndSettle();
      expect(find.text('Steg 2 av 3'), findsOneWidget);
      expect(installer.installCalls, 0);
    });
  });

  group('Steg 2: Om ert skyddsrum', () {
    Future<void> goToStep2(WidgetTester tester, ShelterDatabase db) async {
      await pumpShelterApp(tester, database: db);
      await tester.tap(_button('Hoppa över'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the fields, hints and buttons from Figma',
        (tester) async {
      await goToStep2(tester, openTestDatabase());

      for (final text in [
        'Om ert skyddsrum',
        'Namn eller adress',
        'Antal platser',
        'Byggår',
        'T.ex. Källaren, Storgatan 4',
        'T.ex. 60',
        'T.ex. 1972',
        'Vet inte byggåret',
        'Fortsätt',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('validates places and year in Swedish', (tester) async {
      final db = openTestDatabase();
      await goToStep2(tester, db);

      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '0');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '1900');
      await tester.tap(_button('Fortsätt'));
      await tester.pumpAndSettle();

      expect(find.text('Ange antal platser som ett heltal större än 0.'),
          findsOneWidget);
      expect(find.textContaining('Ange byggåret med fyra siffror'),
          findsOneWidget);
      expect(db.profile.read().setupCompleted, isFalse);
    });

    testWidgets('empty fields are allowed', (tester) async {
      final db = openTestDatabase();
      await goToStep2(tester, db);

      await tester.tap(_button('Fortsätt'));
      await tester.pumpAndSettle();

      final saved = db.profile.read();
      expect(saved.setupCompleted, isTrue);
      expect(saved.name, isNull);
      expect(saved.places, isNull);
      expect(saved.constructionYear, isNull);
      expect(find.text('Byggår okänt'), findsOneWidget);
    });
  });

  group('Steg 3: Vilket byggår stämmer bäst?', () {
    Future<ShelterDatabase> goToStep3(WidgetTester tester) async {
      final db = openTestDatabase();
      await pumpShelterApp(tester, database: db);
      await tester.tap(_button('Hoppa över'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(ProfileForm.nameFieldKey), 'Källaren');
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '40');
      await tester.tap(_button('Vet inte byggåret'));
      await tester.pumpAndSettle();
      return db;
    }

    testWidgets('without AI shows the Swedish notice and no invented guesses', (
      tester,
    ) async {
      await goToStep3(tester);

      expect(find.text('Steg 3 av 3'), findsOneWidget);
      expect(find.text('Vilket byggår stämmer bäst?'), findsOneWidget);
      expect(find.text('Gissa byggåret'), findsOneWidget);
      await tester.tap(find.text('Gissa byggåret'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('inte tillgänglig just nu'),
        findsOneWidget,
      );
      expect(find.text('Hoppa över'), findsOneWidget);
      expect(find.text('Föreslå byggår'), findsNothing);
      expect(
        find.text('Kontrollera – skiljer sig mellan årgångar'),
        findsNothing,
      );
      for (final word in ['Hög', 'Medel', 'Låg']) {
        expect(find.text(word), findsNothing);
      }
    });

    testWidgets('Fortsätt utan byggår saves without a year', (tester) async {
      final db = await goToStep3(tester);

      await tester.tap(_button('Fortsätt utan byggår'));
      await tester.pumpAndSettle();

      final saved = db.profile.read();
      expect(saved.setupCompleted, isTrue);
      expect(saved.name, 'Källaren');
      expect(saved.places, 40);
      expect(saved.constructionYear, isNull);
      expect(find.text('Källaren · Byggår okänt'), findsOneWidget);
    });

    testWidgets('back to step 2 keeps what was typed', (tester) async {
      await goToStep3(tester);

      await tester.tap(_button('Tillbaka och ange byggår'));
      await tester.pumpAndSettle();

      expect(find.text('Steg 2 av 3'), findsOneWidget);
      expect(find.text('Källaren'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
    });
  });
}
