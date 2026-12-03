# Lunora Realms

A Windows-only game library and build tracker for the Lunora ecosystem.

## Current prototype

- Flutter desktop application targeting Windows only.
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

The local backend binds to 127.0.0.1 and is intended to run on the same Windows PC as Lunora Realms. Do not expose the development server directly to the internet.

## Platform direction

Lunora Realms is a Windows-only application. Android support and cross-device synchronization are not part of the project roadmap. Game data remains in the local SQLite database. Local backup and restore can be developed independently without cloud accounts or device synchronization.

## Tech stack

- Flutter / Dart
- SQLite (sqflite_common_ffi on Windows)
- SharedPreferences for theme and backend preferences
- Windows secure storage for Steam session tokens
- Node.js local/deployable Steam backend

## Run the Flutter app

Run `flutter pub get`, then `flutter run -d windows`.

The Steam backend can be started manually with `backend/start.ps1`; on this PC it is also configured to start automatically when the Windows user signs in. See `backend/README.md` for details.
