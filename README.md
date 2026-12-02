# Lunora Realms

A cross-platform PC game library and build tracker for the Lunora ecosystem.

## Current prototype

- Flutter application targeting Windows and Android.
- Six Lunora themes: Botanical, Lavender, Midnight, Moonlight, Rose Garden, Vintage Library.
- Theme-specific SVG decorations on the app background.
- All in-app interface icons use the matching theme icon family
- Each theme has its own pair of background ornaments and matching brand mark; dark themes use contrast-adjusted interface glyphs for legibility. (45 glyphs in five sizes across all six themes), including navigation, actions, library, builds and settings.
- Six matching theme icon variants; Windows title-bar and taskbar icons follow the selected theme at runtime. The executable and shortcut retain the Moonlight default icon.
- Theme preference persisted locally.
- Local SQLite game library.
- Manual game creation with platform, genre and play status.
- Game detail pages with per-game build collections.
- Universal, schema-driven build editor (role, progression, attributes, loadout, abilities, strategy and notes).
- SQLite schema migration from version 1 to version 2 for build storage.
- Responsive desktop/mobile navigation.

## Next milestones

1. Steam integration (OpenID sign-in, owned games import, playtime and achievements where the Steam API exposes them).
2. Game metadata providers and cover artwork.
3. Game-specific build schemas on top of the universal BuildEngine.
4. Character profiles and progression planner.
5. Play journal, achievements and statistics.
6. Windows/Android sync and backup/restore.

## Tech stack

- Flutter / Dart
- SQLite (sqflite on Android, sqflite_common_ffi on desktop)
- SharedPreferences for local preferences
- SVG theme assets

## Run

Run `flutter pub get`, then `flutter run -d windows`.

For Android, run `flutter run -d android`.

## Notes

Steam integration is not connected yet. The Steam API key and OpenID callback must be handled securely; secrets must not be embedded in the desktop or mobile client. The current prototype stores manually added games locally.
