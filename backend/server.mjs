import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';

if (fs.existsSync(new URL('./.env', import.meta.url))) {
  for (const line of fs.readFileSync(new URL('./.env', import.meta.url), 'utf8').split(/\r?\n/)) {
    const match = /^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/.exec(line);
    if (match && !process.env[match[1]]) process.env[match[1]] = match[2].replace(/^['\"]|['\"]$/g, '');
  }
}

const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || '127.0.0.1';
const PUBLIC_BASE_URL = (process.env.PUBLIC_BASE_URL || `http://${HOST}:${PORT}`).replace(/\/$/, '');
const STEAM_API_KEY = process.env.STEAM_WEB_API_KEY || '';
const STATE_TTL_MS = 10 * 60 * 1000;
const TOKEN_TTL_MS = 30 * 24 * 60 * 60 * 1000;
const states = new Map();
const tokens = new Map();
const nonces = new Map();

const json = (res, status, data) => {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'content-length': Buffer.byteLength(body),
    'cache-control': 'no-store',
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET,POST,OPTIONS',
    'access-control-allow-headers': 'authorization,content-type',
  });
  res.end(body);
};
const page = (res, status, title, message) => {
  const body = `<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${title}</title><style>body{font:16px system-ui;background:#202943;color:#faf8ff;display:grid;place-items:center;min-height:90vh}main{max-width:560px;padding:32px;border:1px solid #596584;border-radius:20px;background:#293451}h1{font-size:24px}p{color:#d5d9ea;line-height:1.6}</style><main><h1>${title}</h1><p>${message}</p></main>`;
  res.writeHead(status, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
  res.end(body);
};
const readBody = async (req) => {
  let raw = '';
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 32_000) throw new Error('Request body too large');
  }
  return raw ? JSON.parse(raw) : {};
};
const steamIdFromClaimedId = (value) => {
  const match = /^https?:\/\/steamcommunity\.com\/openid\/id\/(\d{17})$/.exec(value || '');
  return match?.[1] || null;
};
const cleanup = () => {
  const now = Date.now();
  for (const [key, value] of states) if (value.expiresAt < now) states.delete(key);
  for (const [key, value] of tokens) if (value.expiresAt < now) tokens.delete(key);
  for (const [key, expiresAt] of nonces) if (expiresAt < now) nonces.delete(key);
};
const steamApi = async (path, params) => {
  if (!STEAM_API_KEY) throw Object.assign(new Error('Steam Web API key is not configured on the backend.'), { status: 503 });
  const url = new URL(`https://api.steampowered.com/${path}`);
  url.search = new URLSearchParams({ key: STEAM_API_KEY, format: 'json', ...params }).toString();
  const response = await fetch(url, { signal: AbortSignal.timeout(15_000) });
  if (!response.ok) throw Object.assign(new Error(`Steam API returned HTTP ${response.status}`), { status: 502 });
  return response.json();
};
const authenticate = (req) => {
  const match = /^Bearer ([A-Za-z0-9_-]{40,})$/.exec(req.headers.authorization || '');
  if (!match) return null;
  const session = tokens.get(match[1]);
  if (!session || session.expiresAt < Date.now()) return null;
  return session;
};

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') return json(res, 204, {});
  const url = new URL(req.url || '/', PUBLIC_BASE_URL);
  try {
    if (req.method === 'GET' && url.pathname === '/health') {
      return json(res, 200, { ok: true, service: 'lunora-realms-steam', steamKeyConfigured: Boolean(STEAM_API_KEY) });
    }

    if (req.method === 'GET' && url.pathname === '/auth/steam/start') {
      cleanup();
      const state = crypto.randomBytes(32).toString('base64url');
      states.set(state, { status: 'pending', expiresAt: Date.now() + STATE_TTL_MS });
      const returnTo = `${PUBLIC_BASE_URL}/auth/steam/callback?state=${encodeURIComponent(state)}`;
      const auth = new URL('https://steamcommunity.com/openid/login');
      auth.search = new URLSearchParams({
        'openid.ns': 'http://specs.openid.net/auth/2.0',
        'openid.mode': 'checkid_setup',
        'openid.return_to': returnTo,
        'openid.realm': PUBLIC_BASE_URL,
        'openid.identity': 'http://specs.openid.net/auth/2.0/identifier_select',
        'openid.claimed_id': 'http://specs.openid.net/auth/2.0/identifier_select',
      }).toString();
      return json(res, 200, { state, authUrl: auth.toString(), expiresIn: 600 });
    }

    if (req.method === 'GET' && url.pathname === '/auth/steam/callback') {
      cleanup();
      const state = url.searchParams.get('state');
      const pending = state && states.get(state);
      if (!pending || pending.status !== 'pending') return page(res, 400, 'Lunora Realms', 'Ссылка авторизации устарела. Вернись в приложение и начни подключение заново.');
      const params = Object.fromEntries(url.searchParams.entries());
      const claimedId = params['openid.claimed_id'];
      const steamId = steamIdFromClaimedId(claimedId);
      const expectedReturnTo = `${PUBLIC_BASE_URL}/auth/steam/callback?state=${encodeURIComponent(state)}`;
      if (!steamId || params['openid.return_to'] !== expectedReturnTo ||
          params['openid.op_endpoint'] !== 'https://steamcommunity.com/openid/') {
        states.delete(state);
        return page(res, 400, 'Lunora Realms', 'Steam вернул некорректный ответ авторизации.');
      }
      const nonce = params['openid.response_nonce'];
      const nonceTime = nonce ? Date.parse(nonce.slice(0, 20)) : NaN;
      if (!nonce || nonces.has(nonce) || !Number.isFinite(nonceTime) ||
          Math.abs(Date.now() - nonceTime) > 10 * 60 * 1000) {
        states.delete(state);
        return page(res, 400, 'Lunora Realms', 'Ответ авторизации устарел или уже использовался.');
      }
      const verifyParams = new URLSearchParams(Object.entries(params).filter(([key]) => key.startsWith('openid.')));
      verifyParams.set('openid.mode', 'check_authentication');
      const verify = await fetch('https://steamcommunity.com/openid/login', {
        method: 'POST',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: verifyParams,
        signal: AbortSignal.timeout(15_000),
      });
      const verifyText = await verify.text();
      if (!verify.ok || !/^is_valid:true$/m.test(verifyText)) {
        states.delete(state);
        return page(res, 401, 'Lunora Realms', 'Steam не подтвердил подлинность авторизации.');
      }
      nonces.set(nonce, Date.now() + 10 * 60 * 1000);
      pending.status = 'complete';
      pending.steamId = steamId;
      pending.expiresAt = Date.now() + STATE_TTL_MS;
      return page(res, 200, 'Steam подключён', 'Аккаунт подтверждён. Можно вернуться в Lunora Realms: приложение завершит подключение автоматически.');
    }

    if (req.method === 'GET' && url.pathname === '/auth/steam/status') {
      cleanup();
      const state = url.searchParams.get('state') || '';
      const pending = states.get(state);
      if (!pending) return json(res, 404, { error: 'Authorization request expired or not found.' });
      if (pending.status !== 'complete') return json(res, 200, { status: 'pending' });
      const token = crypto.randomBytes(36).toString('base64url');
      tokens.set(token, { steamId: pending.steamId, expiresAt: Date.now() + TOKEN_TTL_MS });
      states.delete(state);
      return json(res, 200, { status: 'complete', token, steamId: pending.steamId });
    }

    const session = authenticate(req);
    if (url.pathname.startsWith('/api/steam/') && !session) {
      return json(res, 401, { error: 'Steam session missing or expired.' });
    }
    if (req.method === 'GET' && url.pathname === '/api/steam/me') {
      const result = await steamApi('ISteamUser/GetPlayerSummaries/v2/', { steamids: session.steamId });
      const player = result.response?.players?.[0];
      if (!player) return json(res, 404, { error: 'Steam profile is unavailable.' });
      return json(res, 200, { steamId: session.steamId, personaName: player.personaname, avatar: player.avatarfull, profileUrl: player.profileurl });
    }
    if (req.method === 'GET' && url.pathname === '/api/steam/games') {
      const result = await steamApi('IPlayerService/GetOwnedGames/v1/', {
        steamid: session.steamId, include_appinfo: '1', include_played_free_games: '1',
      });
      if (!result.response || typeof result.response.game_count !== 'number') {
        return json(res, 403, { error: 'Steam не предоставил список игр. Проверь настройки приватности раздела «Сведения об играх».' });
      }
      const games = (result.response.games || []).map((game) => ({
        appId: game.appid, name: game.name || `Steam App ${game.appid}`,
        playtimeMinutes: game.playtime_forever || 0,
        playtimeTwoWeeksMinutes: game.playtime_2weeks || 0,
        iconUrl: game.img_icon_url ? `https://media.steampowered.com/steamcommunity/public/images/apps/${game.appid}/${game.img_icon_url}.jpg` : null,
        headerUrl: `https://cdn.akamai.steamstatic.com/steam/apps/${game.appid}/header.jpg`,
      }));
      return json(res, 200, { total: result.response.game_count, games });
    }
    if (req.method === 'GET' && /^\/api\/steam\/achievements\/\d+$/.test(url.pathname)) {
      const appId = url.pathname.split('/').pop();
      const result = await steamApi('ISteamUserStats/GetPlayerAchievements/v1/', { steamid: session.steamId, appid: appId });
      return json(res, 200, result.playerstats || {});
    }

    return json(res, 404, { error: 'Not found.' });
  } catch (error) {
    console.error(error);
    return json(res, error.status || 500, { error: error.message || 'Internal server error.' });
  }
});

server.listen(PORT, HOST, () => {
  console.log(`Lunora Realms Steam backend listening on http://${HOST}:${PORT}`);
  if (!STEAM_API_KEY) console.warn('STEAM_WEB_API_KEY is not set. Steam profile and library API calls will be unavailable.');
});
