// Types for the tests (tools/paywall/play.js is plain JavaScript, bundled by wrangler).
export const PLAY_COOKIE: string;
export function forgetTokens(): void;
export function makePlayPass(env: Record<string, unknown>, now?: number): Promise<string>;
export function readPlayPass(value: string | null, env: Record<string, unknown>, now?: number): Promise<boolean>;
