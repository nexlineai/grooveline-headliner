// The Android app's page side (src/app.ts, src/store/play.ts): which app the page runs in, when to ask for a Play review, and the
// ownership and purchase rules against a fake Google Play (the Digital Goods API, PaymentRequest) and a fake Worker (api/play-ack).
import { test, describe } from "node:test";
import assert from "node:assert/strict";
import { REVIEW_MAX, REVIEW_MILESTONES, detectApp, reviewDue } from "../src/app.ts";
import { CAREER_SKU, buyCareer, playState, priceText } from "../src/store/play.ts";
import type { AckAnswer, DigitalGoodsService, PlayDeps } from "../src/store/play.ts";

describe("which app the page runs in", () => {
  test("the launch address says it; a reload keeps it for the visit; the app's referrer as a fallback; a browser is none", () => {
    assert.equal(detectApp("?app=android", "", null), "android");
    assert.equal(detectApp("?app=android-debug", "", null), "android-debug");
    assert.equal(detectApp("", "", "android"), "android", "kept for the visit");
    assert.equal(detectApp("", "android-app://org.grooveline.headliner/", null), "android");
    assert.equal(detectApp("", "https://grooveline.org/", null), "");
    assert.equal(detectApp("?app=ios", "", "nonsense"), "");
  });
});

describe("asking for a review after milestone nights (Zé, 7 Dec: the iPhone's 1.2.1 rule)", () => {
  test("only the milestone nights, only with 2 stars or more", () => {
    assert.deepEqual(REVIEW_MILESTONES, ["first-party", "saturday-shift", "cave-warm-up", "meridian"]);
    assert.equal(reviewDue("first-party", 2, [], false), true);
    assert.equal(reviewDue("first-party", 1, [], false), false);
    assert.equal(reviewDue("some-other-night", 3, [], false), false);
  });
  test("never twice in one visit, never twice for one night, three times at most (CAVE or MERIDIAN, whichever comes first)", () => {
    assert.equal(reviewDue("saturday-shift", 3, ["first-party"], true), false, "already asked this visit");
    assert.equal(reviewDue("first-party", 3, ["first-party"], false), false, "already asked for this night");
    assert.equal(reviewDue("cave-warm-up", 2, ["first-party", "saturday-shift"], false), true);
    assert.equal(REVIEW_MAX, 3);
    assert.equal(reviewDue("meridian", 3, ["first-party", "saturday-shift", "cave-warm-up"], false), false, "three asked: no fourth");
    assert.equal(reviewDue("meridian", 3, ["first-party", "saturday-shift"], false), true, "MERIDIAN first is the third");
  });
});

// A fake Play and Worker.
function fake(o: { owned?: boolean; noService?: boolean; listFails?: boolean; verdict?: AckAnswer; payError?: string; payToken?: string } = {}) {
  const store = new Map<string, string>();
  const calls = { acks: [] as string[], completes: [] as string[], pays: 0 };
  const service: DigitalGoodsService = {
    getDetails: async (ids) => ids.includes(CAREER_SKU) ? [{ itemId: CAREER_SKU, title: "Full career", price: { currency: "EUR", value: "4.99" } }] : [],
    listPurchases: async () => { if (o.listFails) throw new Error("Play is busy"); return o.owned ? [{ itemId: CAREER_SKU, purchaseToken: "tok-owned" }] : []; },
  };
  const deps: PlayDeps = {
    service: async () => (o.noService ? null : service),
    pay: async () => {
      calls.pays++;
      if (o.payError) { const e = new Error(o.payError); e.name = o.payError; throw e; }
      return { purchaseToken: o.payToken ?? "tok-new", complete: async (r) => { calls.completes.push(r); } };
    },
    ack: async (t) => { calls.acks.push(t); return o.verdict === undefined ? { owned: true, acknowledged: true } : o.verdict; },
    store: { get: (k) => store.get(k) ?? null, set: (k, v) => { if (v === null) store.delete(k); else store.set(k, v); } },
  };
  return { deps, store, calls };
}

describe("ownership from Google Play", () => {
  test("a buyer: owned, the purchase sent to the Worker (it acknowledges), the YES remembered; the price in the player's currency", async () => {
    const f = fake({ owned: true });
    const s = await playState(f.deps);
    assert.equal(s.owns, true);
    assert.equal(s.available, true);
    assert.equal(s.price, priceText({ currency: "EUR", value: "4.99" }));
    assert.deepEqual(f.calls.acks, ["tok-owned"], "every launch sends the token: a missed acknowledge is caught up");
    assert.equal(f.store.get("headliner.playOwned"), "1");
  });
  test("not a buyer: not owned and nothing remembered; Play saying 'no purchase' clears an old YES (a refund)", async () => {
    const f = fake({ owned: false });
    f.store.set("headliner.playOwned", "1");
    const s = await playState(f.deps);
    assert.equal(s.owns, false);
    assert.equal(f.store.has("headliner.playOwned"), false);
    assert.deepEqual(f.calls.acks, []);
  });
  test("Play cannot be asked (an old Chrome, the app as a plain tab) or fails: a remembered YES keeps the buyer playing; no YES = locked", async () => {
    for (const o of [{ noService: true }, { listFails: true }]) {
      const yes = fake(o);
      yes.store.set("headliner.playOwned", "1");
      assert.equal((await playState(yes.deps)).owns, true, JSON.stringify(o));
      assert.equal((await playState(fake(o).deps)).owns, false, JSON.stringify(o));
    }
    assert.equal((await playState(fake({ noService: true }).deps)).available, false);
  });
  test("the Worker says the listed purchase is pending or cancelled: not owned, and pending says why", async () => {
    const pending = fake({ owned: true, verdict: { owned: false, pending: true } });
    pending.store.set("headliner.playOwned", "1");
    const s = await playState(pending.deps);
    assert.equal(s.owns, false);
    assert.match(s.message ?? "", /waiting for the payment/);
    assert.equal(pending.store.has("headliner.playOwned"), false);
  });
  test("the Worker cannot tell (not set up, Google down): Play's list decides, but the YES is not remembered", async () => {
    const f = fake({ owned: true, verdict: null });
    assert.equal((await playState(f.deps)).owns, true);
    assert.equal(f.store.has("headliner.playOwned"), false);
  });
});

describe("buying on Google Play", () => {
  test("a purchase: acknowledged through the Worker, Play's sheet closed as a success, owned and remembered", async () => {
    const f = fake();
    assert.deepEqual(await buyCareer(f.deps), { owns: true, message: null });
    assert.deepEqual(f.calls.acks, ["tok-new"]);
    assert.deepEqual(f.calls.completes, ["success"]);
    assert.equal(f.store.get("headliner.playOwned"), "1");
  });
  test("the Worker cannot answer: the sheet still closes as a success (the next launch acknowledges), owned for now", async () => {
    const f = fake({ verdict: null });
    assert.deepEqual(await buyCareer(f.deps), { owns: true, message: null });
    assert.deepEqual(f.calls.completes, ["success"]);
    assert.equal(f.store.has("headliner.playOwned"), false);
  });
  test("pending: success for the sheet, not owned yet, and the player is told", async () => {
    const f = fake({ verdict: { owned: false, pending: true } });
    const r = await buyCareer(f.deps);
    assert.equal(r.owns, false);
    assert.match(r.message ?? "", /waiting for the payment/);
    assert.deepEqual(f.calls.completes, ["success"]);
  });
  test("Google says it is not a purchase: 'fail', not owned", async () => {
    const f = fake({ verdict: { owned: false } });
    assert.equal((await buyCareer(f.deps)).owns, false);
    assert.deepEqual(f.calls.completes, ["fail"]);
  });
  test("the player closes Play's sheet: no message; any other error: a message; nothing sent to the Worker", async () => {
    assert.deepEqual(await buyCareer(fake({ payError: "AbortError" }).deps), { owns: false, message: null });
    const f = fake({ payError: "NotSupportedError" });
    const r = await buyCareer(f.deps);
    assert.equal(r.owns, false);
    assert.match(r.message ?? "", /did not go through/);
    assert.deepEqual(f.calls.acks, []);
  });
});
