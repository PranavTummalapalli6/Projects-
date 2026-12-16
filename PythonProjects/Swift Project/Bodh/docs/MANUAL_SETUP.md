# Manual setup

Steps only you can do (accounts, keys, publishing). Nothing here has been done for you, and none
of it is needed to run the app as an offline guest.

## 1. Apple Developer (team NZZPYJZMR4)

1. In Xcode, open `Bodh.xcodeproj`, select the **Bodh** target → Signing & Capabilities, keep
   "Automatically manage signing" and team NZZPYJZMR4. Do the same for **BodhWidgetsExtension**.
   Xcode registers the App IDs `com.pranav.bodh` and `com.pranav.bodh.widgets`, the App Group
   `group.com.pranav.bodh`, and enables **Sign in with Apple**.
2. Run on your iPhone once to check signing.
3. In App Store Connect create the app: name **Bodh: Daily Indian Wisdom**, subtitle **Daily Gita &
   Ramayana Verses**, bundle ID `com.pranav.bodh`, primary language English.

## 2. Supabase (free plan)

1. Create a new project on the free plan (a free account allows two active projects; your other
   app uses one). Choose a region near most of your users.
2. **Database:** SQL Editor → run `supabase/migrations/20261212000001_core.sql`, then
   `supabase/migrations/20261212000002_quotes.sql`. (Or, with the Supabase CLI linked to the project:
   `supabase db push`.)
3. **Auth → Providers → Apple:** enable it. For native iOS sign-in, put `com.pranav.bodh` in
   *Client IDs*. A Services ID and secret key are only needed for web sign-in, which Bodh doesn't use.
4. **Auth → Providers → Email:** turn it off (Bodh only uses Apple).
5. **Project Settings → API:** copy the **Project URL** and the **anon public** key. Do **not** copy
   the service-role key anywhere.
6. Create `Config/Secrets.xcconfig` from `Config/Secrets.example.xcconfig` and fill in the URL
   (keep the `$(SLASH)` trick) and anon key. Rebuild; the Friends tab now offers Sign in with Apple.

## 3. Keep-alive (GitHub Actions)

Free Supabase projects pause after about a week without activity.

1. Push this repository to GitHub (private is fine).
2. Repository → Settings → Secrets and variables → Actions: add `SUPABASE_URL` and
   `SUPABASE_ANON_KEY` (the same public values as above).
3. Actions → "Supabase keep-alive" → Run workflow once to check it says `HTTP 200`.
   It then runs every other day by itself.

Note: GitHub disables scheduled workflows in a repository with no commits for 60 days; push
something or re-enable the workflow if that happens.

## 4. Invite links (optional, for https links)

Invites already work as `bodh://invite/<token>` links between people who have the app. For
links that open the App Store page when the app isn't installed, you need a web host:

1. Publish the `web/` folder on GitHub Pages. Universal Links need the file at the **root** of a
   domain, so use either your user site (`<username>.github.io`, repository named exactly that) or a
   custom domain. A project site (`<username>.github.io/<repo>`) will not work.
2. Check `https://<host>/.well-known/apple-app-site-association` loads (no redirect, JSON).
3. In `Config/Secrets.xcconfig` set `BODH_INVITE_HOST = <host>` and
   `BODH_APP_ENTITLEMENTS = Config/Bodh-InviteLinks.entitlements`, then rebuild.
4. After the app is on the App Store, replace `APP_STORE_ID` in `web/i/index.html`.
5. Also publish a privacy policy page there (see PRIVACY_AND_SECURITY.md).

## 5. Before release

Work through [APP_STORE_CHECKLIST.md](APP_STORE_CHECKLIST.md). The content blockers are in
[PROGRESS.md](PROGRESS.md).
