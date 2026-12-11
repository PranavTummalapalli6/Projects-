# Setup

## 1. Run the app right now (no accounts, $0)

Requirements: Xcode 16+ (tested with 16.4), iOS 17+ simulator or device.

```bash
open PickleballApp.xcodeproj
```

Choose the **PickleballApp** scheme and an iPhone simulator, then Run. Without Supabase keys, the app runs in
**demo mode** on fictional courts around Fairfax, VA and Cupertino, CA. A "Demo data" chip appears on the map.

- Simulator location: **Features → Location → Custom Location…** (e.g. `38.8458, -77.3060` stands you
  next to "Laurel Creek Park" and triggers the one-tap arrival prompt after ~60 s).
- To report from anywhere in demo mode: **You (profile) → Demo mode → Allow reports from anywhere**, or
  use "Demo: pretend I'm here" in the report sheet.

**Physical iPhone with a free Apple ID:** in Config/Secrets.xcconfig set `APP_BUNDLE_ID = com.yourname.pickleballnow`,
select your Personal Team under Signing & Capabilities, and run. You don't need the $99 program until you want
TestFlight, App Store distribution, or WeatherKit.

## 2. Connect a Supabase backend (free tier)

1. Create a project at supabase.com (free tier: 500 MB database, 1 GB storage).
2. **Authentication → Sign In / Providers → Allow anonymous sign-ins**: enable it. Browsing never needs an account;
   anonymous sessions are created only for the first contribution and can be upgraded later.
3. **Database → Extensions**: `postgis`, `pg_trgm` and `pg_cron` are installed by the migrations. If your
   project restricts extension creation, enable them in the dashboard first.
4. Apply migrations and the demo seed with the Supabase CLI:

   ```bash
   brew install supabase/tap/supabase
   ```

   ```bash
   supabase link --project-ref YOUR_PROJECT_REF
   ```

   ```bash
   supabase db push
   ```

   For a fresh **local** stack (Docker) use `supabase start` then `supabase db reset` (applies migrations + seed.sql).
   Don't load `seed.sql` into a production project; it holds the fictional demo courts.
5. Deploy the cold-start function:

   ```bash
   supabase functions deploy region-discovery
   ```

   `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected automatically. Optionally set `OVERPASS_URL`
   (`supabase secrets set OVERPASS_URL=...`) to point at a self-hosted Overpass later.
6. Configure the app:

   ```bash
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

   Fill in `SUPABASE_URL` (keep the `https:/$()/` form) and the **anon** key from Project Settings → API.
   **Never** put the service-role key in the app or in this file.
7. Go to production mode: `update app_config set value = '"production"' where key = 'environment';`
   This makes simulated GPS locations count for less. Leave `live_gating_enabled = false` until the community
   is big enough that gating live detail to contributors makes sense.

## 2b. Keep-alive and weekly backups (free tier)

Two GitHub Actions workflows live at the root of the GitHub repo (`.github/workflows/pickleball-keepalive.yml`
and `pickleball-backup.yml`). Until their secrets exist they skip without failing.

1. **Make a backup passphrase:** a long random phrase. Store it in your password manager. **Without it the
   backups can't be decrypted**, and it can't be recovered.
2. **Get the database connection string:** Supabase dashboard → **Connect** → **Session pooler**, the URI form.
   Use the pooler, not "Direct connection": the direct one is IPv6-only and GitHub's runners can't reach it.
   Replace `[YOUR-PASSWORD]` with your database password.
3. **Add four repository secrets** in GitHub → repo **Settings → Secrets and variables → Actions → New repository secret**:

   | Name | Value |
   |---|---|
   | `PICKLEBALL_SUPABASE_URL` | Project URL, e.g. `https://abcd.supabase.co` |
   | `PICKLEBALL_SUPABASE_ANON_KEY` | the public anon key |
   | `PICKLEBALL_SUPABASE_DB_URL` | the Session pooler connection string from step 2 |
   | `PICKLEBALL_BACKUP_PASSPHRASE` | the passphrase from step 1 |

4. **Test both:** repo **Actions** tab → each workflow → **Run workflow**. The backup run ends with an artifact
   named `pickleball-db-backup-N`.

**What the backup contains:** all app data (schemas `public` and `private`) plus `auth.users`, AES-256
encrypted. The repository is public and anyone can download its artifacts, so the encryption is what keeps
the data private. Artifacts are kept 90 days; download any you want to keep longer. Photo files in Storage
are **not** included; their database rows are.

**Restoring** into a new, empty Supabase project:
1. Run `supabase db push`. Don't load `seed.sql`.
2. Download and unzip the artifact.
3. Run (it needs `psql`, `pg_restore` and `openssl`):

```bash
TARGET_DB_URL='postgresql://...session-pooler...' BACKUP_PASSPHRASE='...' scripts/restore_backup.sh pickleball-db-YYYYMMDDTHHMMZ.tgz.enc
```

**Two GitHub quirks:**
- GitHub **disables scheduled workflows in a public repo after 60 days with no repository activity**, and
  emails you first. Re-enable them with one click in the Actions tab, or push any commit.
- A failed keep-alive run also emails you, which works as a free "backend is down or paused" alert.

## 3. Importing real facilities

- **City / county datasets, or your own verified list** (CSV or JSON). Columns: `name, latitude, longitude`
  plus any of `courts, pickleball_courts, court_type, indoor_outdoor, lit, play_system, address, city, state,
  postal_code, time_zone, access_type, access_notes, cost_type, day_pass_price, reservation_available`.

  ```bash
  SUPABASE_URL=https://xyz.supabase.co SUPABASE_SERVICE_ROLE_KEY=... node scripts/import_facilities.mjs data/fairfax.csv --source city:fairfax_va
  ```

  Rows are normalized and deduplicated server-side by `import_facility` (same source id → update; within
  60 m, or within 250 m with a similar name → merge into the existing facility).
- **OpenStreetMap**: done automatically and on demand by `region-discovery`. Throttling, caching and a global
  budget are enforced in the database (`region_claim_import`). For bulk/regular imports, move to a scheduled
  job over an OSM extract and reuse `import_facility`. No client changes are needed.

## 4. Moderation (no admin UI yet; use the Supabase SQL editor)

```sql
-- New community courts awaiting review
select id, name, existence_status, existence_confidence, created_at from facilities
where source = 'community' order by created_at desc;

-- Approve a photo / confirm a closure / add an official blackout
update facility_photos set verification_status = 'approved' where id = '...';
update facilities set existence_status = 'closed' where id = '...';
insert into facility_blackouts (facility_id, start_at, end_at, reason, description, source, verification_status, confidence)
values ('...', '2026-10-10 08:00-04', '2026-10-10 18:00-04', 'tournament', 'Regional tournament', 'official', 'verified', 0.95);

-- Open edit suggestions that need a human (closures, "other", high-impact)
select * from facility_edit_suggestions where status = 'open' order by created_at desc;
```

## 5. WeatherKit (after joining the Apple Developer Program)

1. Add the WeatherKit capability to the PickleballApp target (Signing & Capabilities) and enable WeatherKit
   for the App ID in the developer portal.
2. Set `USE_WEATHERKIT = YES` in Config/Secrets.xcconfig.
   The app then uses WeatherKit and falls back to Open-Meteo only if a WeatherKit request fails.

## 6. Tests

```bash
cd Packages/PickleCore && swift test
```

```bash
xcodebuild test -project PickleballApp.xcodeproj -scheme PickleballApp -destination 'platform=iOS Simulator,name=iPhone 16'
```

```bash
./scripts/validate_sql.sh
```

`validate_sql.sh` needs Docker. It applies every migration plus the seed to a throwaway PostGIS 15 container
and runs `supabase/tests/rpc_test.sql`. The test file covers RLS denial, location verification, cooldowns,
integrity down-weighting, live gating, duplicate detection, verification thresholds, fast negative
propagation, edit auto-apply, search, jobs and cold-start throttling.

Edge-function tests (Deno):

```bash
docker run --rm -v "$PWD/supabase/functions/region-discovery:/app" -w /app denoland/deno:2.1.4 deno test normalize_test.ts
```

## Sign in with Apple: token revocation on account deletion

The `apple-revoke` Edge Function needs the Sign in with Apple key (the same `.p8` used for the Supabase client secret).
Run this yourself from the project folder. It sends the key straight to Supabase's encrypted secrets:

```bash
npx supabase secrets set --project-ref bqaaistqyaycfjbsoevf APPLE_KEY_ID=XXXXXXXXXX "APPLE_PRIVATE_KEY=$(grep -v -- ----- ~/path/to/AuthKey_XXXXXXXXXX.p8 | tr -d '\n')"
```

Optional overrides: `APPLE_TEAM_ID` (default NZZPYJZMR4), `APPLE_CLIENT_ID` (default com.vanarp.dinksy).
Deploy changes with `npx supabase functions deploy apple-revoke --project-ref bqaaistqyaycfjbsoevf`.
