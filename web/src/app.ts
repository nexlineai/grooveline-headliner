// Inside the Android app (android/: a Trusted Web Activity, Chrome showing this page full screen). The app opens
// /headliner/?app=android (the sideloaded test build: ?app=android-debug, which cannot use Play Billing). The page then:
// takes chapters 3-12 through Google Play (store/play.ts, never Paddle: Play's rules), hides the App Store badge, the web's
// sign-in and the links out to the radio site, and asks for a Play review after milestone nights.
// Remembered for this visit (sessionStorage), so a reload without the parameter stays in the app. localStorage is shared
// with Chrome's own tabs of grooveline.org, so nothing here is kept there.

export type AppKind = "" | "android" | "android-debug";
const KEPT = "headliner.app";

export function detectApp(search: string, referrer: string, kept: string | null): AppKind {
  const p = new URLSearchParams(search).get("app");
  if (p === "android" || p === "android-debug") return p;
  if (kept === "android" || kept === "android-debug") return kept;
  if (referrer.startsWith("android-app://org.grooveline.headliner")) return "android";
  return "";
}

function session(): Storage | null {
  try { return sessionStorage; } catch { return null; }
}

let kind: AppKind | null = null;
/** Which app this page runs in ("" = a plain browser). */
export function appKind(): AppKind {
  if (kind === null) {
    kind = typeof location === "undefined" ? "" : detectApp(location.search, document.referrer, session()?.getItem(KEPT) ?? null);
    if (kind) session()?.setItem(KEPT, kind);
  }
  return kind;
}
export const inApp = (): boolean => appKind() !== "";

// MARK: - Asking for a review (Google Play's in-app review sheet)
// Zé, 7 Dec 2026 (the iPhone's 1.2.1 rule, mirrored): ask after three milestone nights with 2 or more stars, never twice in one
// sitting: chapter 1's first party (happy free players), chapter 3's Saturday shift (buyers after their first vinyl-by-ear win),
// then chapter 6's CAVE warm-up or chapter 12's MERIDIAN (deep fans), whichever comes first. Play decides whether the sheet really
// shows (its own quota; it stays away from people who already rated). The app's ReviewActivity runs it.

export const REVIEW_MILESTONES = ["first-party", "saturday-shift", "cave-warm-up", "meridian"];
export const REVIEW_MAX = 3;
const ASKED = "headliner.reviewAsked";
const ASKED_NOW = "headliner.reviewAskedThisVisit";
export const REVIEW_INTENT = "intent://review#Intent;scheme=headliner;package=org.grooveline.headliner;end";

/** Pure: is this night, with these stars, a moment to ask? `asked` = milestones already asked for. */
export function reviewDue(nightId: string, stars: number, asked: readonly string[], askedThisVisit: boolean): boolean {
  return REVIEW_MILESTONES.includes(nightId) && stars >= 2 && !askedThisVisit && !asked.includes(nightId) && asked.length < REVIEW_MAX;
}

function askedList(): string[] {
  try {
    const v = JSON.parse(localStorage.getItem(ASKED) ?? "[]");
    return Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : [];
  } catch { return []; }
}

/** Called from the night's CONTINUE (a click: Chrome opens an app link only right after one). `test` = screenshots, demo or the
 * hidden unlock: never ask then. Returns whether it asked. */
export function maybeAskReview(nightId: string, stars: number, test: boolean, open: (url: string) => void = (u) => location.assign(u)): boolean {
  if (appKind() !== "android" || test) return false;
  const asked = askedList();
  if (!reviewDue(nightId, stars, asked, session()?.getItem(ASKED_NOW) === "1")) return false;
  try { localStorage.setItem(ASKED, JSON.stringify([...asked, nightId])); } catch { /* asked anyway */ }
  session()?.setItem(ASKED_NOW, "1");
  open(REVIEW_INTENT);
  return true;
}
