#!/bin/bash
# Sign the Le Snap app bundle. Usage: sign_app.sh <app_path> [identity]
#
# 1. identity given (e.g. "Developer ID Application: ...") -> sign with it,
#    hardened runtime + timestamp (for distribution / notarization).
# 2. else, local certificate from setup-local-signing.sh exists -> sign with
#    it, so Screen Recording permission survives rebuilds.
# 3. else -> ad hoc signature (permission must be re-granted per build).

set -euo pipefail

APP="$1"
IDENTITY="${2:-}"
DIR="${LESNAP_SIGNING_DIR:-$HOME/.lesnap-signing}"
KEYCHAIN="$DIR/lesnap.keychain-db"
PASSFILE="$DIR/keychain-password"

if [ -n "$IDENTITY" ]; then
    echo "Signing with identity: $IDENTITY"
    codesign --force --deep --sign "$IDENTITY" --options runtime --timestamp \
        "$APP"
elif [ -f "$KEYCHAIN" ] && [ -f "$PASSFILE" ]; then
    security unlock-keychain -p "$(cat "$PASSFILE")" "$KEYCHAIN"
    # Sign by certificate hash: unambiguous even if the name is reused.
    HASH="$(security find-identity -p codesigning "$KEYCHAIN" |
        awk '/Le Snap Local Signing/ {print $2; exit}')"
    if [ -z "$HASH" ]; then
        echo "error: no 'Le Snap Local Signing' identity in $KEYCHAIN" >&2
        exit 1
    fi
    echo "Signing with local certificate $HASH"
    # No hardened runtime: library validation needs a Team ID, which a
    # self-signed certificate does not have.
    codesign --force --deep --sign "$HASH" --keychain "$KEYCHAIN" "$APP"
else
    echo "Ad hoc signing (run packaging/macos/setup-local-signing.sh to keep"
    echo "Screen Recording permission across rebuilds)"
    codesign --force --deep --sign - "$APP"
fi
