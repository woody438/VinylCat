#!/usr/bin/env bash
# Sends a Developer ID-signed VinylCat.app to Apple for notarisation, waits, and staples the ticket
# to it, so Gatekeeper opens it on a Mac that has never seen it — offline too.
#
#   scripts/notarize.sh build/VinylCat.app
#
# Credentials, whichever is set:
#   NOTARY_KEY (path to an App Store Connect API key, AuthKey_….p8) + NOTARY_KEY_ID + NOTARY_ISSUER_ID — CI
#   NOTARY_PROFILE, a keychain profile (default "vinylcat") — this Mac, made once with:
#     xcrun notarytool store-credentials vinylcat --key AuthKey_….p8 --key-id … --issuer …
set -euo pipefail
APP="$1"
if [[ -n "${NOTARY_KEY:-}" ]]; then
  AUTH=(--key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")
else
  AUTH=(--keychain-profile "${NOTARY_PROFILE:-vinylcat}")
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
ditto -c -k --keepParent "$APP" "$WORK/VinylCat.zip"
xcrun notarytool submit "$WORK/VinylCat.zip" "${AUTH[@]}" --wait --timeout 30m --output-format json > "$WORK/result.json" \
  || { cat "$WORK/result.json" >&2; echo "notarize.sh: the submission failed" >&2; exit 1; }
STATUS=$(plutil -extract status raw "$WORK/result.json")
ID=$(plutil -extract id raw "$WORK/result.json")
echo "notarisation $ID: $STATUS"
if [[ "$STATUS" != Accepted ]]; then
  xcrun notarytool log "$ID" "${AUTH[@]}" >&2 || true        # Apple's reasons, file by file
  exit 1
fi
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=2 "$APP"             # what Gatekeeper will say to everyone else
