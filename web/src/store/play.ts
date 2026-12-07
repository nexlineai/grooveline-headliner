// Google Play Billing inside the Android app (app.ts). Chrome's docs (developer.chrome.com/docs/android/trusted-web-activity/
// receive-payments-play-billing, read 7 Dec 2026): the Digital Goods API (window.getDigitalGoodsService, Chrome 101+) gives the
// item's price and the player's purchases; the Payment Request API with the method https://play.google.com/billing buys it
// ("total is required but ignored": Play uses the Play Console price); "send the purchase token to your backend to verify and
// acknowledge the purchase. If you don't acknowledge a purchase within three days, Google Play refunds the user": the Worker does
// that (tools/paywall/play.js, POST api/play-ack), after every purchase AND on every launch for any purchase Play lists.
// The lock is in the page from Play's answer, as on the iPhone; the media themselves are not secret (convenience only).
// Ownership rules: a YES the Worker confirmed is remembered in this browser and used when Play cannot be asked (an old Chrome, the
// app falling back to a plain tab), so a hiccup never locks a buyer out; a NO is never remembered. Play saying "no purchase" clears it.

export const PLAY_BILLING = "https://play.google.com/billing";
export const CAREER_SKU = "org.grooveline.headliner.career";
const CACHE = "headliner.playOwned";

export interface ItemDetails { itemId: string; title?: string; price: { currency: string; value: string } }
export interface PurchaseDetails { itemId: string; purchaseToken: string }
export interface DigitalGoodsService {
  getDetails(itemIds: string[]): Promise<ItemDetails[]>;
  listPurchases(): Promise<PurchaseDetails[]>;
}
/** The Worker's answer (play.js); null = it could not tell (not set up, Google or the network failed). */
export type AckAnswer = { owned: boolean; acknowledged?: boolean; pending?: boolean } | null;

export interface PlayDeps {
  service: () => Promise<DigitalGoodsService | null>;
  pay: (sku: string) => Promise<{ purchaseToken: string; complete: (result: "success" | "fail") => Promise<void> }>;
  ack: (purchaseToken: string) => Promise<AckAnswer>;
  store: { get(key: string): string | null; set(key: string, value: string | null): void };
}

export interface PlayState {
  /** Play could be asked (the Digital Goods API answered). */
  available: boolean;
  owns: boolean;
  /** The price as Play gives it, in the player's currency ("€4,99"), or null. */
  price: string | null;
  message: string | null;
}

export function priceText(p: { currency: string; value: string }, locale?: string): string {
  try { return new Intl.NumberFormat(locale, { style: "currency", currency: p.currency }).format(Number(p.value)); } catch { return `${p.value} ${p.currency}`; }
}

const PENDING = "Your purchase is waiting for the payment: chapters 3 to 12 open when it arrives.";

export async function playState(deps: PlayDeps): Promise<PlayState> {
  const remembered = deps.store.get(CACHE) === "1";
  let svc: DigitalGoodsService | null = null;
  try { svc = await deps.service(); } catch { svc = null; }
  if (!svc) return { available: false, owns: remembered, price: null, message: null };
  let price: string | null = null;
  try {
    const d = (await svc.getDetails([CAREER_SKU])).find((x) => x.itemId === CAREER_SKU);
    if (d) price = priceText(d.price);
  } catch { /* the offer shows without a price */ }
  let purchases: PurchaseDetails[];
  try { purchases = await svc.listPurchases(); } catch { return { available: true, owns: remembered, price, message: null }; }
  const mine = purchases.find((p) => p.itemId === CAREER_SKU);
  if (!mine) { deps.store.set(CACHE, null); return { available: true, owns: false, price, message: null }; }
  const verdict = await deps.ack(mine.purchaseToken); // also acknowledges a purchase that is not yet
  if (verdict?.owned === false) {
    deps.store.set(CACHE, null);
    return { available: true, owns: false, price, message: verdict.pending ? PENDING : null };
  }
  if (verdict?.owned) deps.store.set(CACHE, "1");
  return { available: true, owns: true, price, message: null };
}

/** The UNLOCK button (a click: PaymentRequest.show needs one). */
export async function buyCareer(deps: PlayDeps): Promise<{ owns: boolean; message: string | null }> {
  let paid: Awaited<ReturnType<PlayDeps["pay"]>>;
  try {
    paid = await deps.pay(CAREER_SKU);
  } catch (e) {
    const name = (e as { name?: string } | null)?.name;
    return { owns: false, message: name === "AbortError" ? null : "The purchase did not go through. Try again, or RESTORE if you bought it before." };
  }
  const verdict = await deps.ack(paid.purchaseToken);
  // Play took the money (or is waiting for it): close its sheet as a success even when our server could not answer; the next
  // launch acknowledges it (three days' room). Only Google's own "not a purchase" is a failure.
  const refused = verdict?.owned === false && !verdict.pending;
  try { await paid.complete(refused ? "fail" : "success"); } catch { /* the sheet is gone already */ }
  if (refused) return { owns: false, message: "Google Play did not confirm the purchase." };
  if (verdict?.pending) return { owns: false, message: PENDING };
  if (verdict?.owned) deps.store.set(CACHE, "1");
  return { owns: true, message: null };
}

// MARK: - The real things (Chrome in the Android app)

type WithDigitalGoods = Window & { getDigitalGoodsService?: (method: string) => Promise<DigitalGoodsService | null> };

export function realPlayDeps(fetchFn: typeof fetch = (...a) => fetch(...a)): PlayDeps {
  return {
    service: async () => {
      const w = window as WithDigitalGoods;
      return typeof w.getDigitalGoodsService === "function" ? await w.getDigitalGoodsService(PLAY_BILLING) : null;
    },
    pay: async (sku) => {
      const request = new PaymentRequest([{ supportedMethods: PLAY_BILLING, data: { sku } }], { total: { label: "Total", amount: { currency: "USD", value: "0" } } });
      const response = await request.show();
      const token = (response.details as { purchaseToken?: unknown } | null)?.purchaseToken;
      if (typeof token !== "string") { await response.complete("fail").catch(() => {}); throw new Error("no purchase token"); }
      return { purchaseToken: token, complete: (result) => response.complete(result) };
    },
    ack: async (purchaseToken) => {
      try {
        const res = await fetchFn("api/play-ack", {
          method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ purchaseToken }), signal: AbortSignal.timeout(10000),
        });
        if (!res.ok) return null;
        const j = await res.json() as { owned?: unknown; acknowledged?: unknown; pending?: unknown };
        return typeof j.owned === "boolean" ? { owned: j.owned, acknowledged: j.acknowledged === true, pending: j.pending === true } : null;
      } catch { return null; }
    },
    store: {
      get: (k) => { try { return localStorage.getItem(k); } catch { return null; } },
      set: (k, v) => { try { if (v === null) localStorage.removeItem(k); else localStorage.setItem(k, v); } catch { /* private window */ } },
    },
  };
}
