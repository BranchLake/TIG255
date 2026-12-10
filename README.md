# TIG255
Grupparbete TIG255

A Flutter app for Android: a home screen with a collapsible side menu (☰).

## Run the app

1. Install [Flutter](https://docs.flutter.dev/get-started/install) and Android Studio, then check the setup with `flutter doctor`.
2. Start an Android emulator (Android Studio → Device Manager), or connect a phone with USB debugging turned on.
3. In this folder, run:

   ```
   flutter pub get
   flutter run
   ```

Run the tests with `flutter test`.

## Where things are

- `lib/menu_items.dart` – the side menu entries. Add a new section here.
- `lib/pages/` – one file per screen.
- `lib/main.dart` – the app frame: top bar, side menu, and page area.

Note: this Flutter version loads Material widgets from the `material_ui` package, so use
`import 'package:material_ui/material_ui.dart';` instead of `package:flutter/material.dart`.
