# VinylCat site (build B)

Four plain HTML pages, one stylesheet, no build step. Palette and type mirror the app
(`Sources/VinylCat/Support/Theme.swift`): Barlow Condensed + IBM Plex Mono / Sans, dark control-room.

- `index.html` — overview: the six-step loop, the five outcomes, features, voice table, the measured reader table (2026-10-25, three providers over the same 100 records), needs and limits, download, coffee.
- `install.html` — the three install steps, first-run wizard, the self-updater, reporting a problem, where data lives.
- `how-it-works.html` — the six layers with the exact model prompts, which reader to pick and what each costs, Discogs ladder, ranker weights, every knob.
- `compare.html` — VinylCat against the Discogs app, CLZ Music, Record Scanner, VinylAI and VinylBox: eight rows, where it wins,
  where it loses. Source: `output/competitor-comparison_v1_2026-09-09.md`; the page carries its research date, refresh both together.
- `assets/img/` — real screens from `.build/debug/VinylCat --render-ui`, plus the icon from `Resources/AppIcon.icns`.
- `release.json` — the site's own pointer, two fields. `version` is what the pages print; `file` is where `/download` sends people,
  since 0.2.4 the `stable` GitHub release (signed with the Developer ID and notarised) that `.github/workflows/build.yml` republishes on every push to `main`. That URL is stable,
  so the only field that ever needs touching is `version`, when `CFBundleShortVersionString` moves.
  **The app no longer reads this file.** It updates itself from the release stream instead (`Support/Updater.swift`), and the `notes`
  field that used to feed the UPDATE chip is gone with it. Shipping a release is now: bump `CFBundleShortVersionString` in
  `Resources/Info.plist` and `version` here, push to `main`, and CI publishes the build everyone updates to.
  Do **not** put a `scripts/package.sh` DMG here and point `file` at it: a locally built app has no build number and no release
  stream, so `Updater.enabled` is false and whoever installs it can never update again. The download has to be a CI build.
  The DMGs still in `downloads/` are the 0.2.0–0.2.2 releases, kept so old links resolve.
- `assets/js/site.js` — fills in the version and the take-up counters.
- `api/` + `lib/counter.js` — the take-up counter (below). `vercel.json` rewrites `/download` to `api/download.js`.
- `api/report.js` — bug reports from the app (Settings → ABOUT → REPORT A PROBLEM, or REPORT on a record): the app POSTs
  `{title, body, version}` and this files it as a GitHub issue labelled `report` on `woody438/VinylCat`, using `GITHUB_TOKEN`
  from the Vercel project environment (a fine-grained personal access token, Issues read/write on that one repo). Without the
  token it answers 503 and the app offers to save the report as a file. Capped at 100 a day. Local test:
  `GITHUB_TOKEN=$(gh auth token) npm run dev` and `VINYLCAT_REPORT_URL=http://localhost:4174/api/report` on the app.

```bash
npm run dev     # http://localhost:4174 — static pages plus the api/ functions, counters in memory (scripts/dev.mjs)
npm run check   # links, anchors, alt text, tag balance
```

No dependencies: `npm install` has nothing to do.

## Take-up counter

Three integers, nothing else. No IPs, user agents or identifiers are read, kept or logged by the code here
(Vercel's own request logs are the only place an IP ever appears, and only for as long as Vercel keeps them).

| Counter     | Bumped by                                                                    |
|-------------|------------------------------------------------------------------------------|
| `downloads` | every `GET /download` — the download buttons point there; it counts, then 302s to the zip |
| `installs`  | the app's first launch on a Mac (`POST /api/ping {"event":"install"}`, sent once, flag in UserDefaults) |
| `launches`  | every launch of a release build (`POST /api/ping {"event":"launch","version":"0.1.0"}`) |

Per-version (`launches:v:<ver>`) and per-UTC-day (`<key>:d:<yyyy-mm-dd>`) keys are kept alongside for a chart later.
`GET /api/stats` returns the three totals (cached 60 s); the download card on every page shows them and stays
hidden if the API is unreachable. The app's side is `Sources/VinylCat/Support/LaunchPing.swift`: release builds
only, Settings → ABOUT → "Count launches" is the user's switch, `VINYLCAT_PING=1 VINYLCAT_PING_URL=http://localhost:4174/api/ping`
points a dev build at the local server.

### Hosting (done 2026-09-13)

Vercel project `vinyl-cat` (team woody438, Hobby), root directory `site-b`, deploys on every push to `main`. Domain
`vinyl-cat.com` + `www` point at Vercel. Redis store `vinylcat-counters` (Upstash, Free plan: 500k commands/month, region
iad1) is connected to Production and Preview as `KV_REST_API_URL` / `KV_REST_API_TOKEN`. Counts: `curl https://vinyl-cat.com/api/stats`,
or Vercel → Storage → vinylcat-counters → REPL. The steps below are what it took, kept for a rebuild.

### Hosting on Vercel (once)

1. `vercel.com` → Add New Project → import `woody438/VinylCat`, **Root Directory `site-b`**, framework "Other". Deploy.
2. Storage → Marketplace → **Upstash for Redis** (free tier: 10k commands/day, far more than this needs) → connect it to the
   project. It sets `KV_REST_API_URL` / `KV_REST_API_TOKEN`; `lib/counter.js` reads those. Redeploy so the functions see them.
3. Project → Domains → add `vinyl-cat.com` and `www.vinyl-cat.com`; at GoDaddy point the apex A record at Vercel's IP and
   `www` CNAME at `cname.vercel-dns.com` (the Domains page shows the exact values). The GoDaddy site builder page goes away.
4. Check `https://vinyl-cat.com/api/stats` returns `{"downloads":0,"installs":0,"launches":0}` and the card on the front page
   shows the line. Every push to `main` redeploys.

The counts live in Redis, not in the deployment: redeploys, and `vercel --prod` from a laptop, never reset them. To read them
outside the site: the Upstash console's data browser, or `curl https://vinyl-cat.com/api/stats`.

Built 2026-09-09 alongside a second design in `site/` (another session). Pick one, or merge.
