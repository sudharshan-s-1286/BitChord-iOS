#!/bin/bash
# Verify a sideload IPA the way a sideloader will read it: the signature verifies, and the app and
# each embedded extension carry (or not) the app-group entitlement as expected.
# Prints the signature and entitlements for the log. Fails when an expected bundle is missing its
# entitlement or when an unexpected entitlement is present.
#   scripts/verify-ipa.sh <ipa>
#   scripts/verify-ipa.sh <ipa> EXPECT_APP_GROUP  (full IPA: expect app-group entitlement)
#   scripts/verify-ipa.sh <ipa> 0                 (no-ext IPA: expect no app-group entitlement)
set -euo pipefail

IPA=${1:?usage: verify-ipa.sh <ipa>}
[ -f "$IPA" ] || { echo "no IPA at $IPA" >&2; exit 1; }

EXPECT_APP_GROUP=${2:-1}   # default: expect app-group (full IPA)
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
ditto -x -k "$IPA" "$DIR"
APP="$DIR/Payload/BitChord.app"
[ -d "$APP" ] || { echo "$IPA has no Payload/BitChord.app" >&2; exit 1; }

# --deep covers the extensions and frameworks; --strict rejects a bundle changed after signing.
codesign --verify --deep --strict --verbose=2 "$APP"

BUNDLES=("$APP")
if [ -d "$APP/PlugIns" ]; then
  for b in "$APP"/PlugIns/*.appex; do
    [ -e "$b" ] && BUNDLES+=("$b")
  done
fi

for b in "${BUNDLES[@]}"; do
  echo "== $(basename "$b")"
  codesign -dv "$b" 2>&1 | grep -E '^(Identifier|Signature|Format)=' || true
  ENT=$(codesign -d --entitlements :- "$b" 2>/dev/null || true)
  echo "$ENT"

  HAS_GROUP=$(grep -c "com.apple.security.application-groups" <<<"$ENT" || true)

  if [ "$EXPECT_APP_GROUP" = "1" ]; then
    # Full IPA: must have the app-group entitlement
    if [ "$HAS_GROUP" -eq 0 ]; then
      echo "ERROR: $(basename "$b") is missing the app-group entitlement" >&2
      exit 1
    fi
  else
    # No-ext IPA: must NOT have the app-group entitlement
    if [ "$HAS_GROUP" -gt 0 ]; then
      echo "ERROR: $(basename "$b") unexpectedly has the app-group entitlement" >&2
      exit 1
    fi
  fi
done

# For the no-ext IPA, also verify no PlugIns directory exists
if [ "$EXPECT_APP_GROUP" = "0" ] || [ "$EXPECT_APP_GROUP" = "noext" ]; then
  if [ -d "$APP/PlugIns" ]; then
    echo "ERROR: no-extensions IPA still has PlugIns directory" >&2
    exit 1
  fi
fi

echo "OK: $(basename "$IPA") (expected app-group=$EXPECT_APP_GROUP)"