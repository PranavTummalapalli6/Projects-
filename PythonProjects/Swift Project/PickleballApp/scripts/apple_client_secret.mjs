#!/usr/bin/env node
// Builds the "Secret Key (for OAuth)" JWT that Supabase's Apple provider asks for.
// Runs entirely on your Mac: the .p8 key is read locally and never sent anywhere.
//
//   node scripts/apple_client_secret.mjs --key ~/Downloads/AuthKey_ABC123DEFG.p8 --kid ABC123DEFG
//
// Options (defaults are Dinksy's):
//   --team  Apple Team ID              (default NZZPYJZMR4)
//   --sub   Client ID the secret is for (default com.vanarp.dinksy; use your Services ID for web sign-in)
//   --days  Lifetime in days, max 180  (default 180). Apple rejects longer; regenerate before it expires.
import { createPrivateKey, sign } from "node:crypto";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";

const args = Object.fromEntries(process.argv.slice(2).reduce((acc, v, i, a) => (v.startsWith("--") ? [...acc, [v.slice(2), a[i + 1]]] : acc), []));
const keyPath = (args.key ?? "").replace(/^~/, homedir());
const kid = args.kid ?? (keyPath.match(/AuthKey_([A-Z0-9]{10})\.p8$/) ?? [])[1];
const team = args.team ?? "NZZPYJZMR4";
const sub = args.sub ?? "com.vanarp.dinksy";
const days = Math.min(Number(args.days ?? 180), 180);
if (!keyPath || !kid) {
  console.error("Usage: node scripts/apple_client_secret.mjs --key /path/AuthKey_KEYID.p8 [--kid KEYID]");
  process.exit(1);
}

const b64url = (b) => Buffer.from(b).toString("base64url");
const now = Math.floor(Date.now() / 1000);
const header = { alg: "ES256", kid, typ: "JWT" };
const claims = { iss: team, iat: now, exp: now + days * 86400 - 60, aud: "https://appleid.apple.com", sub };
const input = `${b64url(JSON.stringify(header))}.${b64url(JSON.stringify(claims))}`;
const key = createPrivateKey(readFileSync(keyPath));
const signature = sign("sha256", Buffer.from(input), { key, dsaEncoding: "ieee-p1363" });

console.log(`${input}.${b64url(signature)}`);
console.error(`\nFor client ID ${sub}, team ${team}, key ${kid}. Expires ${new Date((now + days * 86400) * 1000).toDateString()} — set a reminder to regenerate.`);
