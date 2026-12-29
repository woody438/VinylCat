#!/usr/bin/env bash
# Signs a built VinylCat.app with a certificate from a .p12, in place of whatever signature it has.
#
#   scripts/sign.sh build/VinylCat.app cert.p12 PASSWORD
#
# The certificate is the Developer ID Application one: hardened runtime, Apple's timestamp and
# the entitlements in Resources/VinylCat.entitlements, which is what scripts/notarize.sh needs
# next. (Without the camera and audio-input entitlements the hardened runtime refuses both
# devices without ever asking.)
#
# VINYLCAT_CERT_NAME="VinylCat Local Signing" signs with the project's old self-signed certificate
# instead. That is only for the bridge build: copies installed before the Developer ID accept
# nothing else. See the bridge step in .github/workflows/build.yml.
#
# The certificate goes into a keychain of its own, made for this and deleted after; the login
# keychain is never touched. CI's secrets come from scripts/apple-signing-to-ci.sh.
set -euo pipefail
APP="$1"
P12="$2"
PASS="$3"
NAME="${VINYLCAT_CERT_NAME:-Developer ID Application: ian Woodall (QD8R4HP8Y6)}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"

KC="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/vinylcat-signing.keychain-db"
KCPASS=$(/usr/bin/openssl rand -hex 16)
SEARCH=$(security list-keychains -d user | tr -d '"')
cleanup() {
  # shellcheck disable=SC2086
  security list-keychains -d user -s $SEARCH
  security delete-keychain "$KC" 2>/dev/null || true
}
trap cleanup EXIT

security delete-keychain "$KC" 2>/dev/null || true
security create-keychain -p "$KCPASS" "$KC"
security set-keychain-settings -lut 3600 "$KC"
security unlock-keychain -p "$KCPASS" "$KC"
security import "$P12" -k "$KC" -P "$PASS" -T /usr/bin/codesign >/dev/null
# Apple's intermediate, which a .p12 exported from Keychain Access leaves out: without it the
# signature carries no chain up to Apple. It is a public certificate.
security import "$HERE/Resources/DeveloperIDG2CA.cer" -k "$KC" >/dev/null 2>&1 || true
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KCPASS" "$KC" >/dev/null
# shellcheck disable=SC2086
security list-keychains -d user -s "$KC" $SEARCH

# By name, not "the first one": a .p12 exported from the login keychain can carry more than one
# identity, and signing with the wrong certificate would break every installed copy's update path.
# Not `find-identity -v`: the old self-signed certificate is never "valid", but codesign takes it.
ID=$(security find-identity -p codesigning "$KC" | awk -v n="$NAME" 'index($0, n) { print $2; exit }')
if [ -z "$ID" ]; then
  echo "sign.sh: no code-signing identity called \"$NAME\" in $P12. It holds:" >&2
  security find-identity -p codesigning "$KC" >&2
  exit 1
fi

case "$NAME" in
  "Developer ID Application"*)
    codesign --force --options runtime --timestamp --entitlements "$HERE/Resources/VinylCat.entitlements" \
      --sign "$ID" --keychain "$KC" "$APP"
    WANT='anchor apple generic' ;;
  *)
    codesign --force --sign "$ID" --keychain "$KC" --timestamp=none "$APP"
    WANT='certificate' ;;
esac
codesign --verify --deep --strict --verbose=2 "$APP"
REQ=$(codesign -d -r- "$APP" 2>&1)
echo "$REQ" | grep "designated"
if ! grep -q "$WANT" <<<"$REQ"; then
  echo "sign.sh: $APP isn't signed with \"$NAME\" — the updater would refuse it" >&2
  exit 1
fi
