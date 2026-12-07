// The Android app's Google Play purchase (tools/paywall/play.js): the Worker asks Google, ACKNOWLEDGES a real purchase (Play refunds it
// after three days otherwise) and sets `hl_play`, which the media gate accepts if the web's PAYWALL is ever on. Google is a fake server
// that checks our service-account JWT with the public key and the token request's documented shape. Also assetlinks.json (tools/app.js).
import { test, describe, beforeEach, afterEach } from "node:test";
import assert from "node:assert/strict";
import { fakeD1 } from "./support/d1.ts";
import { createWorker } from "../tools/app.js";
import type { WorkerEnv } from "../tools/app.js";
import { forgetTokens } from "../tools/paywall/play.js";

const PKG = "org.grooveline.headliner", PRODUCT = "org.grooveline.headliner.career";
const TOKEN = "abcdefghijklmnopqrstuvwxyz.AO-J1Oz_0123456789";
const GATED_FILE = "/headliner/assets/Tracks/paid.m4a";
const worker = createWorker({}, [GATED_FILE]);
const ctx = { waitUntil(p: Promise<unknown>) { void p.catch(() => {}); } };
const realFetch = globalThis.fetch;

interface Purchase { purchaseState: number; acknowledgementState?: number; purchaseType?: number }
let google: { purchases: Map<string, Purchase>; acks: string[]; tokenAsks: number; gets: number; jwtOk: boolean; force: null | number | "throw"; tokenStatus: number; ackStatus: number; publicKey: CryptoKey };
let saJson = "";

async function startGoogle() {
  const pair = await crypto.subtle.generateKey({ name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" }, true, ["sign", "verify"]) as CryptoKeyPair;
  const pem = `-----BEGIN PRIVATE KEY-----\n${Buffer.from(await crypto.subtle.exportKey("pkcs8", pair.privateKey)).toString("base64").replace(/(.{64})/g, "$1\n")}\n-----END PRIVATE KEY-----\n`;
  // The shape of the key file Google Cloud hands out (JSON with "\n" escapes in private_key).
  saJson = JSON.stringify({ type: "service_account", project_id: "p", private_key_id: "kid1", private_key: pem, client_email: "headliner@p.iam.gserviceaccount.com", token_uri: "https://oauth2.googleapis.com/token" });
  google = { purchases: new Map(), acks: [], tokenAsks: 0, gets: 0, jwtOk: true, force: null, tokenStatus: 200, ackStatus: 204, publicKey: pair.publicKey };
  forgetTokens();
  globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
    const url = new URL(typeof input === "string" ? input : input instanceof URL ? input.href : input.url);
    if (url.host === "oauth2.googleapis.com") {
      google.tokenAsks++;
      const form = new URLSearchParams(String(init?.body ?? ""));
      const [h, c, s] = (form.get("assertion") ?? "").split(".");
      try {
        const header = JSON.parse(Buffer.from(h, "base64url").toString()), claims = JSON.parse(Buffer.from(c, "base64url").toString());
        const sigOk = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", google.publicKey, Buffer.from(s, "base64url"), new TextEncoder().encode(`${h}.${c}`));
        google.jwtOk &&= sigOk && init?.method === "POST" && form.get("grant_type") === "urn:ietf:params:oauth:grant-type:jwt-bearer"
          && header.alg === "RS256" && header.kid === "kid1" && claims.iss === "headliner@p.iam.gserviceaccount.com"
          && claims.scope === "https://www.googleapis.com/auth/androidpublisher" && claims.aud === "https://oauth2.googleapis.com/token"
          && claims.exp > claims.iat && claims.exp - claims.iat <= 3600;
      } catch { google.jwtOk = false; }
      if (!google.jwtOk || google.tokenStatus !== 200) return new Response(JSON.stringify({ error: "invalid_grant" }), { status: google.tokenStatus === 200 ? 400 : google.tokenStatus });
      return new Response(JSON.stringify({ access_token: "ya29.fake", expires_in: 3599, token_type: "Bearer" }), { status: 200 });
    }
    if (url.host !== "androidpublisher.googleapis.com") return realFetch(input, init);
    if (new Headers(init?.headers).get("Authorization") !== "Bearer ya29.fake") return new Response("{}", { status: 401 });
    const m = /^\/androidpublisher\/v3\/applications\/([^/]+)\/purchases\/products\/([^/]+)\/tokens\/([^/:]+)(:acknowledge)?$/.exec(url.pathname);
    if (!m) return new Response("{}", { status: 404 });
    const [, pkg, product, token, ack] = m.map((x) => x && decodeURIComponent(x));
    if (ack) {
      google.acks.push(token);
      const p = google.purchases.get(token);
      if (p && google.ackStatus < 300) p.acknowledgementState = 1;
      return new Response(null, { status: google.ackStatus });
    }
    google.gets++;
    if (google.force === "throw") throw new Error("socket hang up");
    if (typeof google.force === "number") return new Response("{}", { status: google.force });
    const p = pkg === PKG && product === PRODUCT ? google.purchases.get(token) : undefined;
    if (!p) return new Response(JSON.stringify({ error: { code: 400, message: "Invalid Value" } }), { status: 400 });
    return new Response(JSON.stringify({ kind: "androidpublisher#productPurchase", acknowledgementState: 0, purchaseType: undefined, ...p }), { status: 200 });
  }) as typeof fetch;
}

let env: WorkerEnv;
beforeEach(async () => {
  await startGoogle();
  env = { DB: fakeD1(), PAYWALL: "off", SESSION_SECRET: "s3cret", PLAY_SERVICE_ACCOUNT: saJson, PLAY_PACKAGE: PKG, PLAY_PRODUCT_ID: PRODUCT, ASSETS: { fetch: async () => new Response("x", { status: 200 }) } };
});
afterEach(() => { globalThis.fetch = realFetch; });

const call = (path: string, init: RequestInit = {}) => worker.fetch(new Request(`https://grooveline.org${path}`, init), env, ctx);
const ackFor = (purchaseToken: unknown, ipAddr = "198.51.100.7") =>
  call("/headliner/api/play-ack", { method: "POST", headers: { "Content-Type": "application/json", "CF-Connecting-IP": ipAddr }, body: JSON.stringify({ purchaseToken }) });
const cookieOf = (r: Response) => (r.headers.get("Set-Cookie") ?? "").split(";")[0];

describe("play-ack: Google says who bought, and the purchase is acknowledged", () => {
  test("a new purchase: owned, acknowledged once, the documented token request, and the hl_play cookie", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 0 });
    const r = await ackFor(TOKEN);
    assert.equal(r.status, 200, await r.clone().text());
    assert.deepEqual(await r.json(), { owned: true, acknowledged: true, test: false });
    assert.deepEqual(google.acks, [TOKEN], "acknowledged exactly once");
    assert.equal(google.jwtOk, true, "RS256, kid, iss, scope, aud, exp within an hour, signature checked with the public key, jwt-bearer grant");
    assert.match(r.headers.get("Set-Cookie") ?? "", /^hl_play=[^;]+; Path=\/headliner; Max-Age=2592000; HttpOnly; Secure; SameSite=Lax$/);
  });
  test("asked again (every launch): not acknowledged twice; the access token is reused", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 0 });
    await ackFor(TOKEN);
    const r = await ackFor(TOKEN);
    assert.deepEqual(await r.json(), { owned: true, acknowledged: true, test: false });
    assert.deepEqual(google.acks, [TOKEN]);
    assert.equal(google.tokenAsks, 1);
  });
  test("a license tester's purchase (purchaseType 0) counts and says so", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 1, purchaseType: 0 });
    assert.deepEqual(await (await ackFor(TOKEN)).json(), { owned: true, acknowledged: true, test: true });
    assert.deepEqual(google.acks, [], "already acknowledged");
  });
  test("pending (the money has not come in), cancelled, unknown token: not owned, never acknowledged, the cookie is cleared", async () => {
    google.purchases.set(TOKEN, { purchaseState: 2 });
    const pending = await ackFor(TOKEN);
    assert.deepEqual(await pending.json(), { owned: false, pending: true });
    assert.match(pending.headers.get("Set-Cookie") ?? "", /^hl_play=; .*Max-Age=0/);
    google.purchases.set(TOKEN, { purchaseState: 1 });
    assert.deepEqual(await (await ackFor(TOKEN)).json(), { owned: false, pending: false });
    assert.deepEqual(await (await ackFor("unknown-token-0123456789abcdef")).json(), { owned: false, pending: false });
    assert.deepEqual(google.acks, []);
  });
  test("the acknowledge fails: still owned (the page retries on the next launch), acknowledged false", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 0 });
    google.ackStatus = 500;
    assert.deepEqual(await (await ackFor(TOKEN)).json(), { owned: true, acknowledged: false, test: false });
  });
  test("when Google or our service account is the problem it is a 502, never 'not owned'", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0 });
    for (const force of [401, 403, 429, 500, "throw"] as const) {
      google.force = force;
      const r = await ackFor(TOKEN, `203.0.113.${String(force).length}`);
      assert.equal(r.status, 502, String(force));
      assert.equal(r.headers.get("Set-Cookie"), null, `${force}: the cookie is left alone`);
    }
    google.force = null;
    forgetTokens();
    google.tokenStatus = 403; // the service account refused at the token step
    assert.equal((await ackFor(TOKEN)).status, 502);
  });
  test("bad input never reaches Google: not JSON, no token, a token of the wrong shape", async () => {
    const notJson = await call("/headliner/api/play-ack", { method: "POST", headers: { "Content-Type": "text/plain" }, body: "x" });
    assert.equal(notJson.status, 400);
    for (const t of [undefined, "", "short", "a/../b".padEnd(40, "x"), "x".repeat(1001), 42]) assert.equal((await ackFor(t)).status, 400, String(t));
    assert.equal(google.gets, 0);
  });
  test("asking again and again stops before Google is asked", async () => {
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 1 });
    let last = 200;
    for (let i = 0; i < 31; i++) last = (await ackFor(TOKEN, `192.0.2.${i}`)).status;
    assert.equal(last, 429, "30 a day per token");
    assert.equal(google.gets, 30);
  });
  test("not set up (no key, an unreadable key, no product): 503", async () => {
    for (const change of [{ PLAY_SERVICE_ACCOUNT: undefined }, { PLAY_SERVICE_ACCOUNT: "{not json" }, { PLAY_PRODUCT_ID: undefined }]) {
      env = { ...env, ...change };
      assert.equal((await ackFor(TOKEN)).status, 503, JSON.stringify(change));
    }
  });
});

describe("the media gate lets a Play buyer through when the web's PAYWALL is on", () => {
  test("no cookie: 403; the cookie from play-ack: 200; a forged or a web sign-in-shaped one: 403", async () => {
    env = { ...env, PAYWALL: "on" };
    google.purchases.set(TOKEN, { purchaseState: 0, acknowledgementState: 1 });
    assert.equal((await call(GATED_FILE)).status, 403);
    const pass = cookieOf(await ackFor(TOKEN));
    assert.match(pass, /^hl_play=.+\..+$/);
    assert.equal((await call(GATED_FILE, { headers: { Cookie: pass } })).status, 200);
    const [body] = pass.slice("hl_play=".length).split(".");
    assert.equal((await call(GATED_FILE, { headers: { Cookie: `hl_play=${body}.AAAA` } })).status, 403);
    assert.equal((await call(GATED_FILE, { headers: { Cookie: `hl_s=${pass.slice("hl_play=".length)}` } })).status, 403);
  });
});

describe("assetlinks.json for the Android app", () => {
  const FP = "14:6D:E9:83:C5:73:06:50:D8:EE:B9:95:2F:34:FC:64:16:A0:83:42:E6:1D:BE:A8:8A:04:96:B2:3F:CF:44:E5";
  test("with the fingerprint set: the Digital Asset Links statement for our package", async () => {
    env = { ...env, ANDROID_CERT_SHA256: `${FP.toLowerCase()}, not-a-fingerprint` };
    const r = await call("/.well-known/assetlinks.json");
    assert.equal(r.status, 200);
    assert.equal(r.headers.get("Content-Type"), "application/json");
    assert.deepEqual(await r.json(), [{ relation: ["delegate_permission/common.handle_all_urls"], target: { namespace: "android_app", package_name: PKG, sha256_cert_fingerprints: [FP] } }]);
  });
  test("without one: the site answers, as before", async () => {
    const passed: string[] = [];
    const google = globalThis.fetch;
    globalThis.fetch = (async (r: Request) => { passed.push(new URL(r.url).pathname); return new Response("site", { status: 404 }); }) as typeof fetch;
    try { assert.equal((await call("/.well-known/assetlinks.json")).status, 404); } finally { globalThis.fetch = google; }
    assert.deepEqual(passed, ["/.well-known/assetlinks.json"]);
  });
});
