# Shelter (Skyddsrum 48h)

A Flutter app, Android first. `README.md` is the product spec, and `ISSUES.md` is the planned work in build order.

## Language: Swedish only

- Every text the user can see is in **Swedish**: labels, buttons, tooltips, hints, error messages, notifications and AI replies. No English UI text, not even placeholders.
- The app forces the `sv_SE` locale in `lib/main.dart`, so Flutter's own texts are Swedish too. Do not add other locales.
- Write numbers the Swedish way: a decimal comma (`2,6 GB`) and a space before `%` (`45 %`).
- Code, comments, identifiers and commit messages may stay in English.

## UI design: Figma

The screens are designed in Figma: [TIG255 Skyddsrumsguide – wireframes](https://www.figma.com/design/LAdKBIgrsoOaSXnOcFaKJr/TIG255-Skyddsrumsguide-%E2%80%93-wireframes).

- Before you build or change a screen, look at its frame through the Figma MCP server (`figma` in `.mcp.json`). Match the layout, the order of the elements and the texts.
- Where Figma and the README disagree on product rules (guardrails, Swedish only, citations), the README wins. Report the conflict.
- Build with Material widgets and the app's theme. Don't hard-code pixel values copied from wireframes unless they matter.

## Imports

`package:material_ui/material_ui.dart` re-exports Flutter's Material library and `GlobalMaterialLocalizations`. Do not also import `flutter_localizations`, or the two imports clash.

## Checks before handing over work

- `flutter analyze`: no issues.
- `flutter test`: all tests pass.

## Fast testing, without an emulator

- **While iterating,** run single files: `flutter test test/foo_test.dart`.
- **To see screens,** run `flutter test screenshot_test`. It renders every screen listed in `screenshot_test/screens_test.dart` as a phone-sized PNG (Pixel 6, real fonts) in `build/screenshots/`. Add a block there for every new screen.
- **Use a device or the emulator only for native code and plugins** (the camera, file storage, the on-device model, permissions), or for a final check of a finished issue. Prefer a real phone over the emulator.

If `CLAUDE.local.md` exists, it says which Flutter install and which emulator to use on that machine.

## Agents

`.claude/agents/` defines four agents. `teamlead` runs the team: start it with `claude --agent teamlead`. The others are `developer`, `tester` and `documenter`.

## Feature docs

`docs/features/<feature>.md` has a step-by-step guide per feature, with screenshots in `docs/images/<feature>/`. `docs/README.md` is the index. Docs are in English and quote the Swedish UI texts exactly. Update the doc when a feature changes.
