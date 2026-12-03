# Architecture

## Application boundaries

Lunora Realms is a standalone Flutter application. It shares the Lunora visual language and the six theme asset collections, but keeps its own database, application state, release cycle and integrations.

## Initial layers

- Presentation: responsive Flutter screens, navigation, dialogs and theme-aware components.
- Domain: game, character, build, equipment, skill and progression models.
- Data: SQLite repositories and local preferences.
- Integrations: Steam OpenID, Steam Web API and future metadata providers.

## Game catalogue rules

Steam is the primary metadata source for Steam-owned games. Manually added games are first-class records and may use a different PC store or a custom executable. A Steam import matches existing records by Steam AppID before creating new records, avoiding duplicate imports.

Steam refreshes update provider-owned fields (playtime and artwork) without overwriting user-owned status, genre, notes, builds or character records. Manually created records are not silently merged by title.

## Steam security

The Windows client talks to the local Lunora Steam backend. The Steam Web API key is stored only in the backend .env file and is never bundled into the application.

Steam OpenID uses https://steamcommunity.com/openid/. The backend validates the returned assertion directly with Steam before issuing an expiring app session token. Login state and OpenID nonces are short-lived and replay-protected. App tokens are stored using Windows secure storage.

The development backend binds to 127.0.0.1:8787. Any separately hosted backend deployment must use HTTPS, a public callback URL, persistent sessions and rate limiting. The supported desktop setup uses the local loopback backend.

Private Steam game details may be unavailable depending on profile privacy settings. The UI must explain this rather than implying the account has no games.

## Themes and artwork

The six Lunora theme asset collections are copied into assets/themes/. Each theme defines its own palette, decorative SVG assets and matching interface icon family.

## Persistence

The Windows application stores games and builds in a local SQLite database under the application support directory. Theme selection and backend URL are stored in SharedPreferences. Steam session tokens are stored using Windows secure storage. Cross-device synchronization is not part of the application architecture.

Database version 3 adds Steam AppID, playtime and artwork metadata. Imports are idempotent by AppID and preserve user-owned game fields.
