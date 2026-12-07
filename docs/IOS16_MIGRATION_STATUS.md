# iOS 16 Migration Status

Branch: `ios16.7-compat` on `sudharshan-s-1286/BitChord-iOS` (fork only; `main` and upstream are
untouched). Target: iPhone 8, iOS 16.7.x, arm64, deployment target 16.0.

This file records what is done and what is verified. Anything not yet run on a device is marked
as such; nothing here claims device success.

---

## 1. Migration work

### Observation framework

The codebase was written against the iOS 17 Observation framework. It now uses
`swift-perception`, with the real macros and tracking wrappers:

| Was | Now |
|---|---|
| `@Observable` | `@Perceptible` |
| `@ObservationIgnored` | `@PerceptionIgnored` |
| `@Bindable` | `Perception.Bindable` |
| `import Observation` | `import Perception` |
| `withObservationTracking` | `withPerceptionTracking` |
| — | view bodies wrapped in `WithPerceptionTracking` |

No fake macro aliases or typealiases remain. 355 view bodies were wrapped; 25 model files were
migrated; 116 files received the import/macro rewrite.

### iOS 17 API removal

Audited and fixed, with fallbacks listed in `IOS16_BUILD_AND_INSTALL.md` §2:
`onGeometryChange`, two-parameter `onChange`, `onChange(of:initial:)`, `ContentUnavailableView`,
`.spring(duration:)`, `symbolEffect` variants, `contentTransition(.symbolEffect)`,
`contentMargins`, `scrollBounceBehavior(.basedOnSize)`, `safeAreaPadding`, `Button(intent:)`,
`AppShortcutsProvider`. `MeshGradient` was already guarded.

### Identifiers and entitlements

- `app.personal.bitchord.ios`, `.widget`, `.share`
- `group.app.personal.bitchord.ios` in all three entitlements files
- No CI-time identifier rewriting; the workflow asserts the permanent values
- `STRIP_APP_GROUP=1` (requires `STRIP_EXTENSIONS=1`) removes only
  `com.apple.security.application-groups` from a copy of the app entitlement, leaving the tracked
  file untouched, and signs the app last so the signature seals the stripped bundle
- `EXPECT_APP_GROUP=0/1` makes `scripts/verify-ipa.sh` assert presence or absence

### UI parity

The port keeps the Android BitChord design: palette, typography, layouts, navigation, artwork
treatment, player, lyrics, animations, icons, interaction patterns. Nothing was simplified to a
generic player and no screen was redesigned. iPhone 8 (4.7", 16:9) is handled by the existing
flexible layouts and the floating-bar width cap; no layout was rebuilt for it.

---

## 2. ONNX Runtime (Automix)

Microsoft deleted `onnxruntime-swift-package-manager`, so the old `exact: "1.24.2"` dependency
could never resolve again (HTTP 404, and `git clone` prompting for a username).

Resolution:

1. **Vendored bindings** — the MIT-licensed Objective-C bindings from the same 1.24.2 tag are
   copied into `BitChordKit/Sources/OnnxRuntimeBindings`, with training-only sources excluded
   exactly as upstream did. `THIRD-PARTY-NOTICES.md` records the provenance and licence.
2. **Repackaged binary** — the official 1.24.2 C pod archive (as mirrored by
   `fdddf/onnxruntime-spm`) is repackaged by `.github/workflows/prepare-onnx.yml`:
   - iOS `MinimumOSVersion` 17.0 → **16.0** on `ios-arm64` and `ios-arm64_x86_64-simulator`
   - framework bundles re-signed ad-hoc
   - macOS slice untouched (14.0)
   - published as release `onnxruntime-1.24.2-ios16`
3. **Checksummed binary target** — `Package.swift` uses `.binaryTarget(url:checksum:)` with
   SHA-256 `84b8f19f8f8f6854827498bca440a6c393ce1086190a9276ec65ede7ea1e2238`
   (52,141,398 bytes), verified after download on macOS.
4. **Package pin** — `Package.resolved` no longer pins the Microsoft package and pins
   `swift-perception` 1.6.0.

Why 16.0 is correct, not a lie: both iOS slices' Mach-O objects declare
`LC_BUILD_VERSION minos 15.1` (device platform 2, simulator platform 7, SDK 18.2). Only the
framework `Info.plist` had been raised to 17.0 by the mirror's maintainer. The repackaging changes
that plist and re-seals the bundle; the static library is not modified.

Both models (`beat_this_int8.onnx`, `vocals_umxhq_int8.onnx`) remain bundled in `Automix`.

---

## 3. CI

| Workflow | Job | Purpose |
|---|---|---|
| `ios16-build.yml` | `build-ipa` | Unsigned arm64 Release build, both IPAs, validation, artifact upload |
| `ios16-build.yml` | `onnx-inference` | Real model load + inference on an iOS simulator; asserts `ORTVersion()` is 1.24.x and both model tests passed |
| `prepare-onnx.yml` | `package` | One-shot repackaging/publishing of the ONNX binary |

`ios16-build.yml` runs on `macos-15` with Xcode 16.4 (required by `swift-perception` 1.6.0's
`swift-syntax < 602` constraint).

---

## 4. Verified results

Filled in from the workflow run on commit `74612e4` (see the run page for logs and artifacts).
The section is updated only with what the logs actually show.

- Package resolution: pending
- arm64 Release compilation: pending
- ONNX model load + inference (simulator): pending
- Full IPA (`BitChord-1.0.2-9.ipa`): pending
- No-ext IPA (`BitChord-noext-1.0.2-9.ipa`): pending

---

## 5. Not verified

- Installation and launch on a physical iPhone 8 (iOS 16.7.16) via Sideloadly.
- Widget and Share extension on a real device.
- Long-run playback, networking and audio behaviour on hardware.

These need the device; compile- and simulator-success is not treated as device proof.

---

## 6. History note

The two upstream commits `42f6594` and `bd665de` are preserved. No reset, revert, or rerun of the
original migration scripts was performed. Corrective work after them:
`095f992`, `de1233b`, `2ac2a30`, `0970dd1`, `f3faead`, `1d2e3cc`, `e711e36`, `d00c4bc`,
`6cea402`, `0017109`, `74612e4`.
