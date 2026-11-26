#!/bin/bash
# Create a self-signed code-signing certificate for local Le Snap builds.
#
# Why: macOS ties Screen Recording permission to an app's code signature.
# Ad hoc signatures change on every rebuild, so each new build loses the
# permission ("Le Snap" stays switched on in System Settings but macOS keeps
# asking). A fixed certificate keeps the same identity across rebuilds.
#
# The certificate lives in its own keychain under ~/.lesnap-signing so it
# never touches the login keychain and works over SSH (no GUI unlock).
# sign_app.sh picks it up automatically. Run once per build machine.
#
# This does not replace an Apple Developer ID: other Macs will still see
# Gatekeeper warnings for downloaded builds.

set -euo pipefail

DIR="${LESNAP_SIGNING_DIR:-$HOME/.lesnap-signing}"
KEYCHAIN="$DIR/lesnap.keychain-db"
PASSFILE="$DIR/keychain-password"
NAME="Le Snap Local Signing"

if [ -f "$KEYCHAIN" ] && [ -f "$PASSFILE" ]; then
    echo "Already set up: $KEYCHAIN"
    security unlock-keychain -p "$(cat "$PASSFILE")" "$KEYCHAIN"
    security find-identity -p codesigning "$KEYCHAIN" | grep "$NAME" || true
    exit 0
fi

mkdir -p "$DIR"
chmod 700 "$DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat >"$TMP/cert.cnf" <<EOF
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$NAME
[ext]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
EOF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cert.cnf" \
    2>/dev/null
P12_PASS="$(openssl rand -hex 16)"
# -legacy: the macOS security tool cannot read OpenSSL 3's default p12 cipher.
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -out "$TMP/id.p12" -passout "pass:$P12_PASS"

openssl rand -hex 24 >"$PASSFILE"
chmod 600 "$PASSFILE"
KC_PASS="$(cat "$PASSFILE")"

security create-keychain -p "$KC_PASS" "$KEYCHAIN"
# No auto-lock timeout and no lock on sleep, so CI-like builds keep working.
security set-keychain-settings "$KEYCHAIN"
security unlock-keychain -p "$KC_PASS" "$KEYCHAIN"
security import "$TMP/id.p12" -k "$KEYCHAIN" -P "$P12_PASS" \
    -T /usr/bin/codesign >/dev/null
# Let codesign use the key without a GUI "allow" prompt.
security set-key-partition-list -S apple-tool:,apple:,codesign: -s \
    -k "$KC_PASS" "$KEYCHAIN" >/dev/null

echo "Created \"$NAME\" in $KEYCHAIN"
security find-identity -p codesigning "$KEYCHAIN" | grep "$NAME"
echo
echo "Rebuild Le Snap; it will be signed with this certificate."
echo "Grant Screen Recording once more after installing that build; later"
echo "rebuilds keep the permission."
