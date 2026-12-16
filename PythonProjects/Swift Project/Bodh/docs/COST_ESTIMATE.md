# Cost estimate

Nothing in this project has been bought or signed up for. Prices and limits below are what the
providers publish as of late 2026 to the best of my knowledge; check them before relying on them.

| Item | Plan | Cost | Notes |
|---|---|---|---|
| Apple Developer Program | Individual | Already paid (annual) | Needed for TestFlight and the App Store |
| Supabase | Free | $0 | Two free projects per account; ~500 MB database; ~50,000 monthly active users for auth; pauses after ~7 days idle (handled by the keep-alive) |
| GitHub Actions keep-alive | Free | $0 | About 15 short runs a month; well within the free minutes even for a private repository |
| GitHub Pages (invite page, privacy policy) | Free | $0 | Universal Links need a user site or a custom domain |
| Custom domain (optional) | — | Roughly $10–20/year | Only if you don't use `<username>.github.io` |
| Push notifications | — | $0 | Not used; reminders are local |
| Fonts, artwork, sound | — | $0 | All system fonts, drawn in code, synthesised |

**Expected running cost: $0/month** beyond the developer membership.

## When the free plan would run out

Database growth is dominated by one `user_days` row (~150–250 bytes with indexes) per signed-in
person per day: about 0.1 MB per person per year. 500 MB therefore covers roughly a few thousand
daily active signed-in users for a year. Guests use no server space. Supabase's Pro plan
(about $25/month) would be the next step; that would need your approval.

The free plan also has no automatic backups you can restore yourself; export the database from the
dashboard occasionally if the social data matters to you.
