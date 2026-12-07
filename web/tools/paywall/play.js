// Google Play purchases of the career (the Android app in android/, a Trusted Web Activity around this game).
//   POST /headliner/api/play-ack {purchaseToken}  -> {owned, acknowledged?, pending?}  (+ the `hl_play` cookie while owned)
// The page gets the token from Play (Digital Goods API, src/store/play.ts) and sends it here after a purchase and on every launch.
// The Worker asks Google whether it is a real purchase of OUR product in OUR app and ACKNOWLEDGES it: Play refunds a purchase that is
// not acknowledged within three days. Chrome's docs (developer.chrome.com/docs/android/trusted-web-activity/receive-payments-play-billing,
// read 7 Dec 2026): "After show() resolves, send the purchase token to your backend to verify and acknowledge the purchase. If you
// don't acknowledge a purchase within three days, Google Play refunds the user and revokes the purchase." Chrome does NOT do it.
// The `hl_play` cookie lets a Play buyer through the media gate if the web's PAYWALL is ever switched on (a Play buyer has no
// email sign-in). The game itself locks chapters 3-12 in the page from Play's own answer, as the iPhone does.
//
// Google Play Developer API v3, as documented (NOT yet checked against a real answer: check it on the first license-tester purchase):
//   access token: POST https://oauth2.googleapis.com/token, form grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=<JWT>,
//     the JWT RS256-signed with the service account's private key: {iss: client_email, scope: .../auth/androidpublisher, aud: token_uri, iat, exp}
//   GET  https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{package}/purchases/products/{productId}/tokens/{token}
//        -> ProductPurchase {purchaseState: 0 purchased | 1 canceled | 2 pending, acknowledgementState: 0 not yet | 1 done, purchaseType: 0 = test}
//   POST .../tokens/{token}:acknowledge
// The service account must be invited in Play Console (Users and permissions) with access to orders; without it Google answers 401/403,
// which is OUR problem and never "not a buyer".
import { rateLimit } from "./accounts.js";
import { b64url, fromB64url, hmac, hmacOk, sha256Hex } from "./crypto.js";
import { json } from "./login.js";
import { clearCookie, setCookie } from "./session.js";

export const PLAY_COOKIE = "hl_play";
const PLAY_DAYS = 30;
const SCOPE = "https://www.googleapis.com/auth/androidpublisher";
export const PLAY_API = "https://androidpublisher.googleapis.com/androidpublisher/v3";
export const GOOGLE_TOKEN_URI = "https://oauth2.googleapis.com/token";
/** Play purchase tokens are long URL-safe strings; anything else never reaches Google. */
const TOKEN_SHAPE = /^[A-Za-z0-9._-]{20,1000}$/;
const enc = new TextEncoder();
const ip = (request) => request.headers.get("CF-Connecting-IP") || "unknown";
const apiBase = (env) => env.PLAY_API_BASE || PLAY_API;

/** The service account key (the JSON file Google Cloud gives once), or null when it is missing or unreadable. */
export function serviceAccount(env) {
  try {
    const sa = typeof env.PLAY_SERVICE_ACCOUNT === "string" ? JSON.parse(env.PLAY_SERVICE_ACCOUNT) : null;
    return sa && typeof sa.client_email === "string" && typeof sa.private_key === "string" ? sa : null;
  } catch { return null; }
}
const configured = (env) => !!(serviceAccount(env) && env.PLAY_PACKAGE && env.PLAY_PRODUCT_ID);

const keys = new Map(); // the imported key, per isolate
async function signingKey(pem) {
  if (!keys.has(pem)) {
    const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----/g, "").replace(/\\n|\s+/g, "")), (c) => c.charCodeAt(0));
    keys.set(pem, await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]));
  }
  return keys.get(pem);
}

export async function googleJwt(sa, now = Date.now()) {
  const iat = Math.floor(now / 1000);
  const header = b64url(enc.encode(JSON.stringify({ alg: "RS256", typ: "JWT", ...(sa.private_key_id ? { kid: sa.private_key_id } : {}) })));
  const claims = b64url(enc.encode(JSON.stringify({ iss: sa.client_email, scope: SCOPE, aud: sa.token_uri || GOOGLE_TOKEN_URI, iat, exp: iat + 3600 })));
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", await signingKey(sa.private_key), enc.encode(`${header}.${claims}`));
  return `${header}.${claims}.${b64url(sig)}`;
}

const tokens = new Map(); // client_email -> {token, until}, per isolate
/** An access token for the Play Developer API (kept until a minute before it runs out). Throws on any failure. */
async function accessToken(env, fetchFn) {
  const sa = serviceAccount(env);
  const kept = tokens.get(sa.client_email);
  if (kept && kept.until > Date.now()) return kept.token;
  const res = await fetchFn(env.GOOGLE_TOKEN_URI || sa.token_uri || GOOGLE_TOKEN_URI, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: await googleJwt(sa) }).toString(),
  });
  const body = await res.json().catch(() => null);
  if (!res.ok || typeof body?.access_token !== "string") throw new Error(`Google refused the service account (${res.status}${body?.error ? ` ${body.error}` : ""})`);
  tokens.set(sa.client_email, { token: body.access_token, until: Date.now() + Math.max(0, (Number(body.expires_in) || 3600) - 60) * 1000 });
  return body.access_token;
}
/** For the tests: forget the kept access tokens. */
export const forgetTokens = () => tokens.clear();

const purchaseUrl = (env, purchaseToken) =>
  `${apiBase(env)}/applications/${encodeURIComponent(env.PLAY_PACKAGE)}/purchases/products/${encodeURIComponent(env.PLAY_PRODUCT_ID)}/tokens/${encodeURIComponent(purchaseToken)}`;

/** The purchase as Google knows it: {status: "ok", purchase} | {status: "not-found"} | {status: "error", detail}.
 * A refusal of OUR request (401/403: the service account or its Play Console permissions), a rate limit or a server error is an
 * error, never "not a buyer". 400, 404 and 410 are what Google answers for a token it does not know for this product. */
export async function lookupPlay(env, purchaseToken, fetchFn = fetch) {
  let res;
  try {
    res = await fetchFn(purchaseUrl(env, purchaseToken), { headers: { Authorization: `Bearer ${await accessToken(env, fetchFn)}` } });
  } catch (e) {
    return { status: "error", detail: `${e?.message ?? e}` };
  }
  if (res.status === 400 || res.status === 404 || res.status === 410) return { status: "not-found" };
  if (!res.ok) return { status: "error", detail: `Google answered ${res.status}` };
  const purchase = await res.json().catch(() => null);
  if (!purchase || typeof purchase.purchaseState !== "number") return { status: "error", detail: "unreadable answer" };
  return { status: "ok", purchase };
}

export async function acknowledgePlay(env, purchaseToken, fetchFn = fetch) {
  try {
    const res = await fetchFn(`${purchaseUrl(env, purchaseToken)}:acknowledge`, {
      method: "POST",
      headers: { Authorization: `Bearer ${await accessToken(env, fetchFn)}`, "Content-Type": "application/json" },
      body: "{}",
    });
    if (!res.ok) console.error(`[play] acknowledge: Google answered ${res.status}`);
    return res.ok;
  } catch (e) {
    console.error(`[play] acknowledge: ${e?.message ?? e}`);
    return false;
  }
}

// MARK: - The `hl_play` cookie (a Play buyer through the media gate)

export async function makePlayPass(env, now = Date.now()) {
  const body = b64url(enc.encode(JSON.stringify({ k: "play", x: Math.floor(now / 1000) + PLAY_DAYS * 86400 })));
  return `${body}.${b64url(await hmac(env.SESSION_SECRET, body))}`;
}
export async function readPlayPass(value, env, now = Date.now()) {
  const [body, sig] = String(value ?? "").split(".");
  if (!body || !sig || !env.SESSION_SECRET) return false;
  try {
    if (!(await hmacOk(env.SESSION_SECRET, body, fromB64url(sig)))) return false;
    const p = JSON.parse(new TextDecoder().decode(fromB64url(body)));
    return p.k === "play" && p.x > Math.floor(now / 1000);
  } catch { return false; }
}

// MARK: - The route

export async function playAck(request, env) {
  if (!configured(env)) return json({ error: "Google Play purchases are not set up yet." }, 503);
  if (!(request.headers.get("Content-Type") || "").toLowerCase().startsWith("application/json")) return json({ error: "bad request" }, 400);
  let body;
  try { body = await request.json(); } catch { return json({ error: "bad request" }, 400); }
  const token = String(body?.purchaseToken ?? "");
  if (!TOKEN_SHAPE.test(token)) return json({ error: "bad purchase token" }, 400);
  if (env.DB && (!(await rateLimit(env, `play-ip:${ip(request)}`, 60, 3600)) || !(await rateLimit(env, `play-tok:${(await sha256Hex(token)).slice(0, 32)}`, 30, 86400)))) {
    return json({ error: "Too many requests. Try again later." }, 429);
  }
  const found = await lookupPlay(env, token);
  if (found.status === "error") { console.error(`[play] ${found.detail}`); return json({ error: "Google Play could not be reached. Try again." }, 502); }
  const p = found.status === "ok" ? found.purchase : null;
  if (!p || p.purchaseState !== 0) {
    // Not ours, refunded/cancelled, or still waiting for the money (pending: it cannot be acknowledged yet, and is not owned).
    return json({ owned: false, pending: p?.purchaseState === 2 }, 200, env.SESSION_SECRET ? { "Set-Cookie": clearCookie(PLAY_COOKIE) } : {});
  }
  const acknowledged = p.acknowledgementState === 1 || (await acknowledgePlay(env, token));
  const headers = env.SESSION_SECRET ? { "Set-Cookie": setCookie(PLAY_COOKIE, await makePlayPass(env), { maxAge: PLAY_DAYS * 86400 }) } : {};
  return json({ owned: true, acknowledged, test: p.purchaseType === 0 }, 200, headers);
}
