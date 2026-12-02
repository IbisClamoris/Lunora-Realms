# Architecture

## Application boundaries

Lunora Realms is a standalone Flutter application. It shares the Lunora visual language and the six theme asset collections, but keeps its own database, application state, release cycle and integrations.

## Initial layers

- Presentation: responsive Flutter screens, navigation, dialogs and theme-aware components.
- Domain: game, character, build, equipment, skill and progression models.
- Data: SQLite repositories and local preferences.
- Integrations: Steam OpenID, Steam Web API and future metadata providers.
- Sync: a later service for encrypted account-linked synchronization and conflict handling.

## Game catalogue rules

Steam is the primary metadata source for Steam-owned games. Manually added games are first-class records and may use a different PC store or a custom executable. A Steam import must match an existing record by Steam AppID before creating a new record, to avoid duplicates.

Provider metadata and user-owned data must remain separate. Refreshing Steam metadata must never overwrite user notes, builds, character records, play status or custom artwork.

## Steam security

Steam OpenID sign-in must be completed through a trusted callback flow. Steam Web API keys must not be embedded in the Flutter client. A small backend or secure proxy will own API credentials and validate identity. The client will receive only the minimum user-scoped data needed for library import.

Private Steam game details may be unavailable depending on profile privacy settings. The UI must explain this rather than implying the account has no games.

## Themes and artwork

The six Lunora theme asset collections are copied into assets/themes/. Each theme defines its own palette and decorative SVG assets. The application icon, Windows taskbar/window icon and Android launcher icon will be implemented as theme-aware platform assets in a dedicated follow-up milestone.

## Persistence

The current prototype stores manually added games in a local SQLite database under the application support directory. Theme selection is stored in SharedPreferences. Future schema changes must use explicit SQLite migrations and must preserve existing user data.
