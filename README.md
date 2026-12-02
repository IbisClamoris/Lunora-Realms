# Lunora Realms

A cross-platform PC game library and build tracker for the Lunora ecosystem.

## Current prototype

- Flutter application targeting Windows and Android.
- Six Lunora themes: Botanical, Lavender, Midnight, Moonlight, Rose Garden, Vintage Library.
- Theme-specific SVG decorations on the app background.
- Theme preference persisted locally.
- Local SQLite game library.
- Manual game creation with platform, genre and play status.
- Responsive desktop/mobile navigation.

## Planned modules

1. Steam integration (OpenID sign-in, owned games import, playtime and achievements where the Steam API exposes them).
2. Game detail pages and metadata providers.
3. Build editor with game-specific schemas.
4. Character profiles and progression planner.
5. Play journal, achievements and statistics.
6. Windows/Android sync and backup/restore.
7. Theme-aware app, taskbar and launcher icons.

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
