# VinylCat

Hands-free vinyl cataloguing for macOS: hold a record up to the camera, it photographs it, reads the label or cover,
finds the release on Discogs, speaks the result, and files it in a local database with a value in your currency
(with an optional two-way sync to your Discogs Collection, off until you switch it on).

Website, download and how it works: **[vinyl-cat.com](https://vinyl-cat.com)**. Current version: 0.2.4.

## Install

1. Download **[VinylCat.zip](https://github.com/woody438/VinylCat/releases/download/stable/VinylCat.zip)** and
   double-click it to unzip.
2. Drag **VinylCat** onto **Applications** and open it. macOS asks once whether to open an app downloaded from the
   internet: click **Open**.

VinylCat is signed with an Apple Developer ID and notarised by Apple. It needs macOS 15 or later on an Apple silicon
Mac, and from then on it [updates itself](#updates).

## First run

The app opens with a setup wizard (Welcome → Permissions → Discogs → Vision model → Preferences → Ready) that walks
through everything below and tests each piece. Re-run it any time from Settings → "Run setup again".

## What the wizard sets up

1. **Discogs token** — create an account, make a personal access token at discogs.com/settings/developers, paste it in
   **Settings → Discogs → Personal token → Save**, then **Test Discogs**. Without a token the app still looks records up
   (25 requests/min instead of 60) but cannot add them to your Collection. **Adding matches to your Discogs
   Collection is off on a fresh install** — switch it on in the wizard's Discogs step, or later under
   **Settings → "Add matches to my Collection"**. Until you do, VinylCat neither writes to nor pulls from Discogs.
2. **Vision model key** — pick a reader in **Settings → Identification** and paste that provider's key: Anthropic
   (Claude 5.5 — Haiku ~$0.0005, Sonnet ~$0.010, Opus ~$0.020 per scan; Opus is the default rung), OpenAI
   (GPT-5.6 Luna, ~$0.0008) or Google (Gemini 3.8 Flash, ~$0.002). Then **Test model** after you've captured one
   photo. With the `ant` CLI signed in, the Claude reader uses a short-lived token and stores no key. Without any
   key the app runs on local OCR + catalogue numbers only — this works well on labels, worse on artwork-heavy covers.
3. **Permissions** — allow Camera, Microphone and Speech Recognition when macOS asks. (Building it yourself
   without the Developer ID certificate signs it ad hoc, and macOS then asks again after each rebuild.)

## Run

```bash
scripts/build-app.sh debug --run     # build + assemble build/VinylCat.app + launch
scripts/test.sh                      # 146 self-checks (ranker, catalogue numbers, engine, voice, store, import, coffee, spend, updates, reports)
.build/debug/VinylCat --diagnose     # permissions, cameras, keys, Discogs reachability
.build/debug/VinylCat --render-ui ui # every screen/state as PNG, no camera needed
.build/debug/VinylCat --make-test-images img && .build/debug/VinylCat --pipeline-test img/*.png
```

## Scanning

- Set the format in the top bar (or say **"forty-fives" / "twelve inch" / "albums"**). It filters the Discogs search.
- Hold the record steady and sharp for ~0.6 s → chime → it reads, searches, and speaks:
  **Matched** (green) · **N matches — press 1–9 or say the number, N for none** (orange) · **Show me the label** (blue) ·
  **Try again** (amber) · **Not found → review queue** (red) · **Already catalogued** (amber) · **Error → review queue** (red).
- One photo per record, the identifying one. Extra photos only when you ask: **F** / "flip" for the B-side, **P** /
  "add photo", or say "back cover", "gatefold", "disc two". The record closes again after each.
- Thumbs down — **W** / "wrong record" — keeps the record and its evidence for tuning but takes it out of the counts,
  the value and your Discogs Collection, and puts it in the Review tab to fix.
- The bottom bar always lists the keys and words that work right now: SPACE capture · F flip · U undo · W wrong record ·
  P add photo · S skip · D done · R review · N none · 1–9 pick · RETURN add anyway · ESC start over.
- The rail's meters: **DISCOGS** calls used this minute (from Discogs' own headers, back to 0/60 a minute after the last
  call), **LLM COST** this session with the month to date underneath (amber past the figure in Settings → Identification,
  default $5 — a warning, never a stop), **REVIEW** the queue. After a Collection pull the app prices every record that
  has no value yet, one Discogs call every 2.2 s; the rail says "Pricing N of M · leave the app open" while it runs, and it
  carries on from where it left off next launch.

### Voice commands

| Say | Does |
|---|---|
| capture | force a shot now |
| flip / B-side · label · back cover · gatefold · disc two · add photo | take that extra photo for the last record |
| skip | skip what is being asked for (label, retry) — to the review queue |
| done | close the record |
| undo | remove the last extra photo, then the record |
| wrong record | thumbs down: out of the counts and Discogs, into the Review tab |
| review / later | park it for the Review tab |
| again | retake the identification shot |
| one … nine ("number four", "number seven") / none | pick from the candidate list |
| add anyway | keep a second copy of a duplicate |
| forty-fives · twelve inch · albums | switch session format |
| pause / resume · manual mode / auto mode | stop / start auto-capture |

Voice is off until you click VOICE in the top bar (Settings → Voice → "Listen from launch" changes that).

## Sharing the app

```bash
scripts/package.sh      # release build, notarised → output/VinylCat_vN_YYYY-MM-DD.dmg (app + Applications shortcut + "Read me first.txt")
```

The recipient needs macOS 15 or later on an Apple silicon Mac (the build is arm64 only; add `--arch arm64 --arch x86_64`
to the `swift build` calls in `scripts/build-app.sh` for an Intel Mac).

It is signed and notarised like the published build, so it opens with a double-click. That needs the `vinylcat`
notarytool profile on this Mac, which `scripts/apple-signing-to-ci.sh` saves ([Setting it up](#setting-it-up)).

After it opens, the setup wizard asks for Camera, Microphone and Speech Recognition and checks Dictation is on; they
click ALLOW on each, once. They then enter their own Discogs token and model key — none of yours is in the DMG.
Release builds send one anonymous tick to vinyl-cat.com per launch (the word "launch" and the version, nothing else) so
you can see take-up on the site's download card; Settings → ABOUT switches it off. Debug builds never send it.

Updates: the app installs them itself — see [Updates](#updates). Their database and photos live in their own
Application Support folder and survive the swap.

Shipping a release: bump `CFBundleShortVersionString` in `Resources/Info.plist` and `version` in
`site-b/release.json`, push to `main`, and the build workflow signs it, has Apple notarise it and publishes the
`stable` release that every copy updates to. The site is still the front door for first installs, and `/download` points straight at that
release's `VinylCat.zip`, so there is nothing else to copy anywhere — Vercel deploys the site from `main`.

Do not put a `scripts/package.sh` DMG on the site and point `release.json` at it instead. A locally built app
carries no build number and no release stream, so `Updater.enabled` is false and whoever installs it is stuck on
that build for good. `package.sh` is for handing someone a one-off copy, not for the download link.

## Updates

VinylCat updates itself. Every build GitHub Actions publishes carries its own build number and the release stream
it came from, and the app checks at launch and every four hours. A newer build is installed when you are between
records — never mid-scan or mid-import — and takes a second or two: the app quits, swaps itself and reopens. The
catalogue, the photos and the keys are untouched, and because every build is signed with the same certificate macOS
treats it as the same app, so Camera, Microphone and Speech permissions carry over.

Left to itself it is silent. An amber UPDATE chip appears in the top bar only when a build is waiting that it has
not installed yet — because a scan is open, or because you turned off installing on its own. Clicking it shows
what's new and INSTALL NOW.

Two streams, switched in **Settings → UPDATES**:

| release | where it comes from | who gets it |
| --- | --- | --- |
| `stable` | every push to `main` | everyone |
| `preview` | whichever pull request built last | only with **Get preview builds** on |

Switch previews off again while running one and main's build is *older* by number, so it is not offered as an
update: **BACK TO MAIN RELEASE** installs it there and then. Otherwise the next build from main carries you back.

An update is only ever installed if it is VinylCat signed with this project's Apple Developer ID (team `QD8R4HP8Y6`):
without that check, anything that could write to the release page could replace the app.

**Copies from before the Developer ID** (build 6 and earlier, up to 0.2.3) accept only the self-signed certificate those
builds carried, and look at the release called `latest`. That release therefore holds one frozen *bridge* build, signed
with the old certificate, which installs as usual and then moves itself on to `stable`. macOS sees a new signer, so those
copies are asked for Camera, Microphone and Speech once more. Nobody should download the bridge by hand. Keep the
`latest` release and the `SIGNING_CERT_*` secrets for as long as old copies may still turn up.

### Setting it up

One-off, on this Mac:

1. **Keychain Access → login → My Certificates → "Developer ID Application: ian Woodall" → right-click → Export…** as a
   `.p12`, with a password.
2. **[App Store Connect → Users and Access → Integrations](https://appstoreconnect.apple.com/access/integrations/api) →
   Team Keys → +**, access *Developer*. Download the `AuthKey_….p8` (offered once only) and copy the Issuer ID above the
   list.
3. ```bash
   scripts/apple-signing-to-ci.sh ~/Desktop/Certificates.p12 ~/Downloads/AuthKey_XXXXXXXXXX.p8 ISSUER_ID
   ```
   It checks the certificate and that Apple accepts the key, then sets the five repository secrets. Keep the files and
   the password in your password manager and delete the copies.

Without those secrets CI publishes nothing: a build on `main` fails rather than ship something macOS would block. The
certificate expires in January 2028; its replacement carries the same team ID, so updates carry on across it.

Builds made here with `scripts/build-app.sh` stamp a date for a version and no stream, so they take no part in
updates and say so in Settings. Only CI's builds update themselves.

Bug reports: REPORT A PROBLEM in Settings → ABOUT, or REPORT on a record in the Library. The note, the last 150 log
lines and the record's scan evidence (both optional, keys masked) go to vinyl-cat.com/api/report, which files a GitHub
issue labelled `report` here. If that fails the sheet offers SAVE AS FILE.

## Where things live

- Database: `~/Library/Application Support/VinylCat/VinylCat.sqlite` · Photos: `…/VinylCat/Photos/`
- CSV export: `output/vinylcat_export_vN_YYYY-MM-DD.csv` (Library → Export CSV)
- Keys and tokens: `~/Library/Application Support/VinylCat/keys.json`, mode 0600 (not the login keychain).
