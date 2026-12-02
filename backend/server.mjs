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
      const identity = params['openid.identity'];
      const steamId = steamIdFromClaimedId(claimedId);
      const expectedReturnTo = new URL(PUBLIC_BASE_URL + '/auth/steam/callback?state=' + encodeURIComponent(state));
      let returnedTo;
      try { returnedTo = new URL(params['openid.return_to'] || ''); } catch { returnedTo = null; }
      const returnToMatches = returnedTo && returnedTo.origin === expectedReturnTo.origin &&
        returnedTo.pathname === expectedReturnTo.pathname && returnedTo.searchParams.get('state') === state;
      const endpointUrl = new URL(params['openid.op_endpoint'] || 'http://invalid');
      const endpointMatches = endpointUrl.origin === 'https://steamcommunity.com' && ['/openid', '/openid/login'].includes(endpointUrl.pathname.replace(/\/+$/, ''));
      const signed = (params['openid.signed'] || '').split(',');
      const requiredSigned = ['op_endpoint', 'claimed_id', 'identity', 'return_to', 'response_nonce', 'assoc_handle'];
      let validationError = null;
      if (!steamId) validationError = 'Steam ID РІ РѕС‚РІРµС‚Рµ РёРјРµРµС‚ РЅРµРёР·РІРµСЃС‚РЅС‹Р№ С„РѕСЂРјР°С‚.';
      else if (identity !== claimedId) validationError = 'Steam РІРµСЂРЅСѓР» СЂР°Р·РЅС‹Рµ identity Рё claimed_id.';
      else if (!returnToMatches) validationError = 'РђРґСЂРµСЃ РІРѕР·РІСЂР°С‚Р° Steam РЅРµ СЃРѕРІРїР°РґР°РµС‚ СЃ Р·Р°РїСЂРѕСЃРѕРј Lunora.';
      else if (!endpointMatches) validationError = 'РќРµРёР·РІРµСЃС‚РЅС‹Р№ OpenID endpoint.';
      else if (params['openid.ns'] !== 'http://specs.openid.net/auth/2.0' || params['openid.mode'] !== 'id_res') validationError = 'РќРµРІРµСЂРЅС‹Р№ С„РѕСЂРјР°С‚ OpenID-РѕС‚РІРµС‚Р°.';
      else if (!requiredSigned.every((field) => signed.includes(field))) validationError = 'РџРѕРґРїРёСЃСЊ Steam РЅРµ РїРѕРєСЂС‹РІР°РµС‚ РѕР±СЏР·Р°С‚РµР»СЊРЅС‹Рµ РїРѕР»СЏ.';
      if (validationError) {
        pending.status = 'failed';
        pending.error = validationError;
        pending.expiresAt = Date.now() + STATE_TTL_MS;
        return page(res, 400, 'Lunora Realms', validationError);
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
      if (pending.status === 'failed') return json(res, 200, { status: 'failed', error: pending.error || 'Steam authorization failed.' });
      if (pending.status !== 'complete') return json(res, 200, { status: 'pending' });
      const token = crypto.randomBytes(36).toString('base64url');
      tokens.set(token, { steamId: pending.steamId, expiresAt: Date.now() + TOKEN_TTL_MS });
      states.delete(state);
      return json(res, 200, { status: 'complete', token, steamId: pending.steamId });
    }

    if (req.method === 'GET' && url.pathname === '/api/steam/catalog') {
      const term = (url.searchParams.get('term') || '').trim().slice(0, 80);
      if (term.length < 2) return json(res, 400, { error: 'Search term must contain at least 2 characters.' });
      const storeUrl = new URL('https://store.steampowered.com/api/storesearch/');
      storeUrl.search = new URLSearchParams({ term, l: 'english', cc: 'de' }).toString();
      const response = await fetch(storeUrl, {
        headers: { 'user-agent': 'LunoraRealms/1.0' },
        signal: AbortSignal.timeout(12_000),
      });
      if (!response.ok) return json(res, 502, { error: 'Steam Store returned HTTP ' + response.status });
      const payload = await response.json();
      const games = (payload.items || [])
        .filter((item) => item.type === 'app' && Number.isInteger(item.id))
        .slice(0, 20)
        .map((item) => ({
          appId: item.id,
          name: item.name,
          imageUrl: item.tiny_image || null,
          headerUrl: 'https://cdn.akamai.steamstatic.com/steam/apps/' + item.id + '/header.jpg',
          price: item.price?.final_formatted || null,
        }));
      return json(res, 200, { total: payload.total || games.length, games });
    }
    if (req.method === 'GET' && /^\/api\/store\/app\/\d+$/.test(url.pathname)) {
      const appId = url.pathname.split('/').pop();
      const storeUrl = new URL('https://store.steampowered.com/api/appdetails');
      storeUrl.search = new URLSearchParams({ appids: appId, l: 'english', cc: 'de' }).toString();
      const response = await fetch(storeUrl, {
        headers: { 'user-agent': 'LunoraRealms/1.0' },
        signal: AbortSignal.timeout(12_000),
      });
      if (!response.ok) return json(res, 502, { error: 'Steam Store returned HTTP ' + response.status });
      const payload = await response.json();
      const entry = payload[appId];
      if (!entry?.success || !entry.data) return json(res, 404, { error: 'Steam Store details are unavailable for this app.' });
      const game = entry.data;
      return json(res, 200, {
        appId: Number(appId),
        name: game.name || '',
        type: game.type || '',
        shortDescription: game.short_description || '',
        description: game.detailed_description || '',
        headerImage: game.header_image || '',
        developers: game.developers || [],
        publishers: game.publishers || [],
        releaseDate: game.release_date?.date || '',
        genres: (game.genres || []).map((item) => item.description).filter(Boolean),
        categories: (game.categories || []).map((item) => item.description).filter(Boolean),
        platforms: game.platforms || {},
        website: game.website || '',
        storeUrl: 'https://store.steampowered.com/app/' + appId + '/',
        price: game.price_overview?.final_formatted || (game.is_free ? 'Free to Play' : ''),
      });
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
      const [playerResult, schemaResult, globalResult] = await Promise.allSettled([
        steamApi('ISteamUserStats/GetPlayerAchievements/v1/', { steamid: session.steamId, appid: appId }),
        steamApi('ISteamUserStats/GetSchemaForGame/v2/', { appid: appId }),
        steamApi('ISteamUserStats/GetGlobalAchievementPercentagesForApp/v2/', { gameid: appId }),
      ]);
      if (playerResult.status !== 'fulfilled') throw playerResult.reason;
      const player = playerResult.value.playerstats || {};
      if (player.success === false) {
        return json(res, 404, { error: player.error || 'Steam achievements are unavailable for this game.' });
      }
      const schema = schemaResult.status === 'fulfilled'
        ? schemaResult.value.game?.availableGameStats?.achievements || [] : [];
      const global = globalResult.status === 'fulfilled'
        ? globalResult.value.achievementpercentages?.achievements || [] : [];
      const playerByName = new Map((player.achievements || []).map((item) => [item.apiname, item]));
      const globalByName = new Map(global.map((item) => [item.name, Number(item.percent)]));
      const names = new Set([...schema.map((item) => item.name), ...playerByName.keys()]);
      const achievements = [...names].map((apiName) => {
        const definition = schema.find((item) => item.name === apiName) || {};
        const progress = playerByName.get(apiName) || {};
        return {
          apiName,
          name: definition.displayName || apiName,
          description: definition.description || '',
          icon: definition.icon || '',
          iconGray: definition.icongray || '',
          hidden: Number(definition.hidden || 0) === 1,
          achieved: Number(progress.achieved || 0) === 1,
          unlockTime: Number(progress.unlocktime || 0),
          rarity: globalByName.get(apiName) ?? null,
        };
      });
      return json(res, 200, {
        appId: Number(appId),
        gameName: player.gameName || '',
        achievements,
        source: { player: true, schema: schemaResult.status === 'fulfilled', global: globalResult.status === 'fulfilled' },
      });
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
