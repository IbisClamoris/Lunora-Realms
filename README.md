# Lunora Realms

A cross-platform game library and build tracker for the Lunora ecosystem.

## Current prototype

- Flutter application targeting Windows and Android.
- Six Lunora themes with individual palettes, decorative ornaments and matching interface icon families.
- Theme-aware Windows window/taskbar icon.
- Local SQLite game library and manual game creation.
- Game detail pages and universal schema-driven build editor.
- Steam backend foundation: Steam OpenID login, secure session storage, owned-game import, playtime and cover metadata.
- Steam imports are idempotent by AppID and preserve user-managed game status, genre and builds.

## Steam setup (Windows development)

1. Create a Steam Web API key at https://steamcommunity.com/dev/apikey.
2. Open PowerShell in the backend folder and run `./setup.ps1`. Enter the key locally; it is written to the ignored backend/.env file and is never embedded in the app.
3. Start the local service with `node server.mjs`.
4. Check http://127.0.0.1:8787/health. The response should show `steamKeyConfigured: true`.
5. Launch Lunora Realms and use the Steam card to connect, then import the library.

The local backend binds to 127.0.0.1 and is intended for Windows development only. Android or remote use requires a deployed HTTPS backend and a configured backend URL. Do not expose the development server directly to the internet.

## Next milestones

1. Steam achievements UI and richer profile details.
2. Store metadata provider and improved game artwork.
3. Game-specific build schemas on top of the universal BuildEngine.
4. Character profiles and progression planner.
5. Play journal, achievements and statistics.
6. Windows/Android sync and backup/restore.

## Tech stack

- Flutter / Dart
- SQLite (sqflite on Android, sqflite_common_ffi on desktop)
- SharedPreferences for theme and backend preferences
- Platform secure storage for Steam session tokens
- Node.js local/deployable Steam backend

## Run the Flutter app

Run `flutter pub get`, then `flutter run -d windows`.

For Android, run `flutter run -d android`.

See `backend/README.md` for backend details and deployment requirements.
