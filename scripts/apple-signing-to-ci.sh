#!/usr/bin/env bash
# Gives GitHub Actions what it needs to sign VinylCat with the Developer ID and have Apple
# notarise it. Run once; again only when the certificate (expires January 2028) or key is replaced.
#
#   scripts/apple-signing-to-ci.sh CERT.p12 AuthKey_XXXXXXXXXX.p8 ISSUER_ID
#
# CERT.p12    Keychain Access → login → My Certificates → "Developer ID Application: ian Woodall"
#             → right-click → Export… → .p12, with a password.
# AuthKey     https://appstoreconnect.apple.com/access/integrations/api → Team Keys → + →
#             name "VinylCat notarisation", access Developer → Download (offered once only).
# ISSUER_ID   the UUID above the list on that same page.
#
# It proves the .p12 holds the right identity and that Apple accepts the key, then sets five
# repository secrets through `gh`; nothing is printed or left on the clipboard. Afterwards keep
# the .p12, its password and the .p8 in your password manager and delete the files.
# Anyone holding them can ship software in your name.
set -euo pipefail
NAME="${VINYLCAT_CERT_NAME:-Developer ID Application: ian Woodall (QD8R4HP8Y6)}"
REPO=woody438/VinylCat
if [[ $# -ne 3 ]]; then
  echo "usage: scripts/apple-signing-to-ci.sh CERT.p12 AuthKey_XXXXXXXXXX.p8 ISSUER_ID   (see the top of this file)" >&2
  exit 1
fi
P12="$1"; P8="$2"; ISSUER="$3"
for f in "$P12" "$P8"; do [[ -f "$f" ]] || { echo "No such file: $f" >&2; exit 1; }; done
KEY_ID=$(basename "$P8" .p8); KEY_ID=${KEY_ID#AuthKey_}
if [[ ! "$KEY_ID" =~ ^[A-Z0-9]+$ ]]; then
  echo "$P8 should keep the name Apple gave it, AuthKey_<key id>.p8 — the key's id is read from it." >&2
  exit 1
fi
gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login" >&2; exit 1; }

read -r -s -p "Password you set when exporting $(basename "$P12"): " PASS
echo

# A throwaway keychain proves the file carries the identity CI will ask for by name.
KC="${TMPDIR:-/tmp}/vinylcat-cert-check.keychain-db"
KCPASS=$(/usr/bin/openssl rand -hex 16)
trap 'security delete-keychain "$KC" 2>/dev/null || true' EXIT
security delete-keychain "$KC" 2>/dev/null || true
security create-keychain -p "$KCPASS" "$KC"
security unlock-keychain -p "$KCPASS" "$KC"
if ! security import "$P12" -k "$KC" -P "$PASS" -T /usr/bin/codesign >/dev/null 2>&1; then
  echo "That password didn't open $P12." >&2
  exit 1
fi
FOUND=$(security find-identity -p codesigning "$KC" || true)
if ! grep -qF "$NAME" <<<"$FOUND"; then
  echo "$P12 has no code-signing identity called \"$NAME\". It holds:" >&2
  echo "$FOUND" >&2
  exit 1
fi
echo "Certificate: OK"

if ! xcrun notarytool history --key "$P8" --key-id "$KEY_ID" --issuer "$ISSUER" >/dev/null; then
  echo "Apple didn't accept that key and issuer id." >&2
  exit 1
fi
echo "Notarisation key: OK"

base64 -i "$P12" | tr -d '\n' | gh secret set DEVELOPER_ID_P12 --repo "$REPO"
printf '%s' "$PASS"           | gh secret set DEVELOPER_ID_PASSWORD --repo "$REPO"
gh secret set NOTARY_KEY_P8 --repo "$REPO" < "$P8"
printf '%s' "$KEY_ID"         | gh secret set NOTARY_KEY_ID --repo "$REPO"
printf '%s' "$ISSUER"         | gh secret set NOTARY_ISSUER_ID --repo "$REPO"

# The same key for scripts/package.sh on this Mac.
xcrun notarytool store-credentials vinylcat --key "$P8" --key-id "$KEY_ID" --issuer "$ISSUER" >/dev/null \
  && echo "Saved here too, as the notarytool profile \"vinylcat\"."

echo
echo "Done. Put the .p12, its password and the .p8 in your password manager, then delete the files."
