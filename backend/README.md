# Lunora Realms Steam backend

The Flutter app never contains the Steam Web API key. This local Node.js service handles Steam OpenID verification and calls the Steam Web API.

## Requirements

- Node.js 20 or newer
- A Steam Web API key created at https://steamcommunity.com/dev/apikey

## Configure

Run PowerShell in this folder:

    .\setup.ps1

The script asks for the API key locally and writes it to .env. The file is ignored by Git.

## Start

    node server.mjs

The service listens on http://127.0.0.1:8787. Check http://127.0.0.1:8787/health.

## Current endpoints

- GET /auth/steam/start - creates a short-lived OpenID state and returns the Steam login URL.
- GET /auth/steam/callback - validates the OpenID response directly with Steam.
- GET /auth/steam/status?state=... - exchanges a completed login for a short-lived app session token.
- GET /api/steam/me - Steam profile summary.
- GET /api/steam/games - owned games, AppIDs, cover URLs and playtime.
- GET /api/steam/catalog?term=... - public Steam Store catalog search (no linked account required).
- GET /api/store/app/:appId - public Steam Store metadata, descriptions, genres, publishers and release date.
- GET /api/steam/achievements/:appId - achievements exposed by Steam for a game.

## Security and deployment

The default configuration binds only to loopback and is intended for the Windows desktop prototype. The backend keeps API keys out of the client, verifies OpenID with Steam, expires login states and app tokens, and rejects reused/stale OpenID nonces.

For remote/mobile use, deploy behind HTTPS, set HOST=0.0.0.0 and PUBLIC_BASE_URL to the public HTTPS origin, then configure the app's backend URL. Do not expose this development server directly to the internet. Use a persistent session store and rate limiting before production deployment.

Steam may omit owned games when the account's game details are private. The API response is treated as unavailable rather than an empty library.
