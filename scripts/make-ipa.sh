#!/bin/zsh
# Build a Release IPA for testers to sideload (AltStore, SideStore, Sideloadly, ...): the app and
# its two extensions, ad-hoc signed with their entitlements so the sideloader re-signs them with
# the tester's own Apple ID and remaps the shared app group. No Apple Developer account is needed
# here.
#   scripts/make-ipa.sh              -> build/BitChord-<version>-<build>.ipa
#   STRIP_EXTENSIONS=1 scripts/make-ipa.sh
#                                    -> ... without PlugIns
#                                      (free-account installs cannot carry an app group; the
#                                      main app still plays, widgets/Share are absent)
#   STRIP_APP_GROUP=1 scripts/make-ipa.sh
#                                    -> ... without PlugIns and without the app-group entitlement
#                                      (free-team sideload fallback). Requires STRIP_EXTENSIONS=1.
# IPA_SUFFIX=noext names the second artefact differently. JOBS=n caps parallel compile jobs.
set -euo pipefail
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
# Macro-plugin LLVM profiling output must not land in the source tree.
export LLVM_PROFILE_FILE="${LLVM_PROFILE_FILE:-${TMPDIR:-/tmp}/llvm-%p.profraw}"
cd "$(dirname "$0")/.."

if [ "${STRIP_APP_GROUP:-0}" = "1" ] && [ "${STRIP_EXTENSIONS:-0}" != "1" ]; then
  echo "ERROR: STRIP_APP_GROUP=1 requires STRIP_EXTENSIONS=1" >&2
  exit 1
fi

DERIVED=.derived-release
EXTRA=()
if [ -n "${SOURCE_PACKAGES:-}" ]; then
  EXTRA+=(-clonedSourcePackagesDirPath "$SOURCE_PACKAGES")
fi
xcodebuild build -workspace BitChord.xcworkspace -scheme BitChord -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$DERIVED" -jobs "${JOBS:-3}" -quiet \
  "${EXTRA[@]}" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  IPHONEOS_DEPLOYMENT_TARGET=16.0 \
  CLANG_ENABLE_CODE_COVERAGE=NO \
  ENABLE_CODE_COVERAGE=NO \
  -skipPackagePluginValidation -skipMacroValidation \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

APP="$DERIVED/Build/Products/Release-iphoneos/BitChord.app"
[ -d "$APP" ] || { echo "no app at $APP" >&2; exit 1; }
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$APP/Info.plist")

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"
STAGED="$STAGE/Payload/BitChord.app"

# ---- app-group entitlement stripping (no-ext IPA only) ----
# Never modify the tracked original entitlement file: work on a copy in the staging directory.
ORIG_ENTITLEMENTS="App/Config/BitChord.entitlements"
ENTITLEMENTS="$ORIG_ENTITLEMENTS"
if [ "${STRIP_APP_GROUP:-0}" = "1" ]; then
  cp "$ORIG_ENTITLEMENTS" "$STAGE/Stripped_BitChord.entitlements"
  /usr/libexec/PlistBuddy -c "Delete :com.apple.security.application-groups" \
    "$STAGE/Stripped_BitChord.entitlements" 2>/dev/null || true
  ENTITLEMENTS="$STAGE/Stripped_BitChord.entitlements"
fi

if [ "${STRIP_EXTENSIONS:-0}" = "1" ]; then
  rm -rf "$STAGED/PlugIns"
fi

# Inside out: embedded frameworks, then each extension with its own entitlements, then the app
# last, so its signature seals the final bundle after PlugIns and frameworks are settled.
find "$STAGED" -name "*.framework" -type d -prune | while read -r fw; do
  codesign --force --sign - --timestamp=none "$fw"
done
if [ -d "$STAGED/PlugIns/BitChordWidgetExtension.appex" ]; then
  codesign --force --sign - --timestamp=none --entitlements App/Config/BitChordWidget.entitlements \
    "$STAGED/PlugIns/BitChordWidgetExtension.appex"
fi
if [ -d "$STAGED/PlugIns/BitChordShareExtension.appex" ]; then
  codesign --force --sign - --timestamp=none --entitlements App/Config/BitChordShare.entitlements \
    "$STAGED/PlugIns/BitChordShareExtension.appex"
fi
codesign --force --sign - --timestamp=none --entitlements "$ENTITLEMENTS" "$STAGED"

mkdir -p build
SUFFIX=""
[ -n "${IPA_SUFFIX:-}" ] && SUFFIX="-$IPA_SUFFIX"
OUT="build/BitChord${SUFFIX}-$VERSION-$BUILD.ipa"
rm -f "$OUT"
(cd "$STAGE" && zip -qry - Payload) > "$OUT"
echo "$OUT ($(du -h "$OUT" | cut -f1))"

EXPECT_GROUP=1
[ "${STRIP_APP_GROUP:-0}" = "1" ] && EXPECT_GROUP=0
scripts/verify-ipa.sh "$OUT" "$EXPECT_GROUP"
if [ -n "${IPA_OUTPUT_FILE:-}" ]; then
  printf '%s' "$OUT" > "$IPA_OUTPUT_FILE"
fi
