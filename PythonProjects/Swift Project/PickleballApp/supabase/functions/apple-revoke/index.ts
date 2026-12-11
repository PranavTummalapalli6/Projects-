// Called by the app right before deleting an account that signed in with Apple.
// Body: { "authorization_code": "<fresh code from ASAuthorizationAppleIDCredential>" }
// Secrets (set with `npx supabase secrets set`): APPLE_PRIVATE_KEY, APPLE_KEY_ID; optional APPLE_TEAM_ID, APPLE_CLIENT_ID.
import { type AppleConfig, revokeWithCode } from "./apple.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { status: "method_not_allowed" });

  // Who is asking? Must be a signed-in (non-anonymous) user.
  const auth = req.headers.get("Authorization") ?? "";
  const userRes = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { Authorization: auth, apikey: ANON_KEY } });
  if (!userRes.ok) return json(401, { status: "unauthorized" });
  const user = await userRes.json() as { is_anonymous?: boolean; identities?: { provider: string; id?: string; identity_data?: { sub?: string } }[] };
  if (user.is_anonymous) return json(403, { status: "account_required" });
  const appleIds = (user.identities ?? []).filter((i) => i.provider === "apple").map((i) => i.identity_data?.sub ?? i.id).filter(Boolean);
  if (appleIds.length === 0) return json(200, { status: "not_apple" });

  const keyPem = Deno.env.get("APPLE_PRIVATE_KEY");
  const keyId = Deno.env.get("APPLE_KEY_ID");
  if (!keyPem || !keyId) return json(503, { status: "not_configured" });
  const cfg: AppleConfig = {
    privateKeyPem: keyPem, keyId,
    teamId: Deno.env.get("APPLE_TEAM_ID") ?? "NZZPYJZMR4",
    clientId: Deno.env.get("APPLE_CLIENT_ID") ?? "com.vanarp.dinksy",
  };

  let code = "";
  try { code = String((await req.json()).authorization_code ?? ""); } catch { /* empty body */ }
  if (code.length < 10 || code.length > 2000) return json(400, { status: "code_required" });

  try {
    const { appleSub } = await revokeWithCode(cfg, code);
    // The code must belong to this account's Apple ID (it can't revoke someone else's).
    if (appleSub && !appleIds.includes(appleSub)) return json(403, { status: "apple_id_mismatch" });
    return json(200, { status: "revoked" });
  } catch (e) {
    console.error(String(e));
    return json(502, { status: "apple_error" });
  }
});
