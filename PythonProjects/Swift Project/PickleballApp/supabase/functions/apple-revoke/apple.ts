// Sign in with Apple token revocation helpers (App Store Review Guideline 5.1.1(v)).
// Apple docs: "Generate and validate tokens" and "Revoke tokens" (appleid.apple.com/auth/token, /auth/revoke).

const APPLE = "https://appleid.apple.com";

export interface AppleConfig {
  teamId: string;
  keyId: string;
  clientId: string; // the app's bundle ID for native sign-in
  privateKeyPem: string; // contents of AuthKey_XXXXXXXXXX.p8
}

const b64url = (data: Uint8Array | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

function pemToDer(pem: string): ArrayBuffer {
  const body = pem.replace(/\\n/g, "\n").replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  const raw = atob(body);
  const out = new Uint8Array(new ArrayBuffer(raw.length));
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out.buffer;
}

/** Short-lived ES256 client secret (5 minutes is plenty for one exchange + revoke). */
export async function clientSecret(cfg: AppleConfig, now = Math.floor(Date.now() / 1000)): Promise<string> {
  const key = await crypto.subtle.importKey("pkcs8", pemToDer(cfg.privateKeyPem), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const header = b64url(JSON.stringify({ alg: "ES256", kid: cfg.keyId, typ: "JWT" }));
  const claims = b64url(JSON.stringify({ iss: cfg.teamId, iat: now, exp: now + 300, aud: APPLE, sub: cfg.clientId }));
  // WebCrypto ECDSA signatures are already raw r||s (IEEE P1363), which is what JWS ES256 wants.
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${header}.${claims}`)));
  return `${header}.${claims}.${b64url(sig)}`;
}

export function decodeJwtPayload(jwt: string): Record<string, unknown> {
  const part = jwt.split(".")[1] ?? "";
  const json = atob(part.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((part.length + 3) % 4));
  return JSON.parse(json);
}

type Fetch = typeof fetch;

/** Exchanges a fresh authorization code for a refresh token, then revokes it. Returns Apple's user id (sub). */
export async function revokeWithCode(cfg: AppleConfig, code: string, doFetch: Fetch = fetch): Promise<{ appleSub: string | null }> {
  const secret = await clientSecret(cfg);
  const form = (o: Record<string, string>) => new URLSearchParams(o).toString();
  const headers = { "Content-Type": "application/x-www-form-urlencoded" };

  const tokenRes = await doFetch(`${APPLE}/auth/token`, {
    method: "POST", headers,
    body: form({ client_id: cfg.clientId, client_secret: secret, code, grant_type: "authorization_code" }),
    signal: AbortSignal.timeout(15_000),
  });
  const token = await tokenRes.json().catch(() => ({})) as { refresh_token?: string; access_token?: string; id_token?: string; error?: string };
  if (!tokenRes.ok || (!token.refresh_token && !token.access_token)) {
    throw new Error(`apple token exchange failed: ${tokenRes.status} ${token.error ?? ""}`.trim());
  }
  const appleSub = token.id_token ? String(decodeJwtPayload(token.id_token).sub ?? "") || null : null;

  const [value, hint] = token.refresh_token ? [token.refresh_token, "refresh_token"] : [token.access_token!, "access_token"];
  const revokeRes = await doFetch(`${APPLE}/auth/revoke`, {
    method: "POST", headers,
    body: form({ client_id: cfg.clientId, client_secret: secret, token: value, token_type_hint: hint }),
    signal: AbortSignal.timeout(15_000),
  });
  if (!revokeRes.ok) throw new Error(`apple revoke failed: ${revokeRes.status}`);
  return { appleSub };
}
