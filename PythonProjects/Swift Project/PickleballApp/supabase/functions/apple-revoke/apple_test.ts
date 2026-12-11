import { clientSecret, decodeJwtPayload, revokeWithCode } from "./apple.ts";

const assert = (c: unknown, m: string) => { if (!c) throw new Error(m); };

async function testConfig() {
  const kp = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", kp.privateKey));
  let s = ""; for (const b of der) s += String.fromCharCode(b);
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(s).match(/.{1,64}/g)!.join("\n")}\n-----END PRIVATE KEY-----`;
  return { kp, cfg: { teamId: "TEAM123456", keyId: "KEY1234567", clientId: "com.vanarp.dinksy", privateKeyPem: pem } };
}

Deno.test("client secret is a valid ES256 JWT for Apple", async () => {
  const { kp, cfg } = await testConfig();
  const jwt = await clientSecret(cfg, 1_700_000_000);
  const [h, c, sig] = jwt.split(".");
  const claims = decodeJwtPayload(jwt);
  assert(claims.iss === "TEAM123456" && claims.sub === "com.vanarp.dinksy" && claims.aud === "https://appleid.apple.com", "claims");
  assert((claims.exp as number) - (claims.iat as number) === 300, "short-lived");
  const raw = Uint8Array.from(atob(sig.replace(/-/g, "+").replace(/_/g, "/") + "==".slice(0, (4 - sig.length % 4) % 4)), (x) => x.charCodeAt(0));
  const ok = await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, kp.publicKey, raw, new TextEncoder().encode(`${h}.${c}`));
  assert(ok, "signature verifies");
});

Deno.test("escaped newlines in the secret still parse", async () => {
  const { cfg } = await testConfig();
  await clientSecret({ ...cfg, privateKeyPem: cfg.privateKeyPem.replace(/\n/g, "\\n") });
});

Deno.test("exchanges the code then revokes the refresh token", async () => {
  const { cfg } = await testConfig();
  const calls: { url: string; body: URLSearchParams }[] = [];
  const idToken = `x.${btoa(JSON.stringify({ sub: "001234.apple" })).replace(/=+$/, "")}.y`;
  const fake = (async (url: string, init: RequestInit) => {
    calls.push({ url, body: new URLSearchParams(String(init.body)) });
    return url.endsWith("/auth/token")
      ? new Response(JSON.stringify({ refresh_token: "r-tok", access_token: "a-tok", id_token: idToken }), { status: 200 })
      : new Response("", { status: 200 });
  }) as typeof fetch;
  const r = await revokeWithCode(cfg, "c-code-123456", fake);
  assert(r.appleSub === "001234.apple", "returns apple sub");
  assert(calls[0].body.get("grant_type") === "authorization_code" && calls[0].body.get("code") === "c-code-123456", "exchange");
  assert(calls[1].url.endsWith("/auth/revoke") && calls[1].body.get("token") === "r-tok" &&
    calls[1].body.get("token_type_hint") === "refresh_token", "revoke");
});

Deno.test("a failed exchange throws and never calls revoke", async () => {
  const { cfg } = await testConfig();
  let revokeCalled = false;
  const fake = (async (url: string) => {
    if (url.endsWith("/auth/revoke")) revokeCalled = true;
    return new Response(JSON.stringify({ error: "invalid_grant" }), { status: 400 });
  }) as typeof fetch;
  let threw = false;
  try { await revokeWithCode(cfg, "expired-code-1", fake); } catch { threw = true; }
  assert(threw && !revokeCalled, "throws without revoking");
});
