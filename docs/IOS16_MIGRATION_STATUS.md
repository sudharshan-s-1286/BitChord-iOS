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

### App icon

Xcode 26 reads the `*.icon` Icon Composer bundles, but Xcode 16.4 does not. Without a classic
asset-catalog icon the build failed with:

```
error: None of the input catalogs contained a matching ... app icon set named "AppIcon"
```

`scripts/render-appicons.py` now renders the same artwork (background gradient plus the three
wave paths from each `.icon`) into legacy opaque PNGs at every size the catalog asks for, and
`ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` is honoured:

| App icon set | Source `.icon` | Artwork |
|---|---|---|
| `AppIcon` | `AppIcon.icon` | pink gradient, white waves |
| `AppIconGlassDark` | `AppIconGlassDark.icon` | dark gradient, pink waves |
| `AppIconGlassClear` | `AppIconGlassClear.icon` | light glass gradient, white waves and glow |
| `AppIconGlassClearDark` | `AppIconGlassClearDark.icon` | dark glass gradient, white waves and glow |
| `AppIconMonochrome` | `AppIconMonochrome.icon` | light gradient, near-black waves |

All 13 sizes are opaque 8-bit RGB; the 1024 marketing icon has no alpha. The primary and all four
alternate identities are preserved; nothing was replaced with a placeholder.

---

## 2. ONNX Runtime removed (Automix)

The ONNX Runtime path was not viable on the iPhone 8 target: the upstream Swift package was
deleted, the re-hosted binary added tens of megabytes and a second toolchain pin, and the two
models made analysis slow and memory-hungry. It has been removed from the app entirely:

- no `onnxruntime` binary target, no `OnnxRuntimeBindings` target, no package pin
- no model files, model sessions, inference calls, mel/STFT model front ends or model tests
- no ONNX workflow, download step, release asset requirement or test plan
- Automix analysis is now the C++ DSP pass only (`AutomixAnalyzer`): tempo, beat grid from
  autocorrelation, downbeats, key, vocal likelihood, energy curves, structure and mix anchors

There is no "AI result" without a model runtime: ``TrackAnalysis`` is filled from measured DSP
features, and a track that yields no tempo is recorded as unanalysed rather than given a fake
estimate. Playback and the transition planner fall back to a plain crossfade when evidence is
missing.

---

## 3. Performance work

Targeted changes, all code-level. No iPhone 8 benchmark is claimed: the canvas is an iPhone 8, but
the only execution environment available here is the CI simulator and the macOS host.

| Area | What changed |
|---|---|
| Memory | The model runtime, both ONNX models (13.5 MB on disk), the model sessions and the mel/STFT spectrogram buffers are gone. Analysis no longer builds a second stereo copy for the vocal front end. |
| Audio analysis | The DSP pass runs on `TrackAnalyzer`'s own serial `DispatchQueue` at the budget's QoS (`utility` for Efficient, `userInitiated` otherwise), never on Swift's cooperative pool and never on the main actor. Head/region analysis now decodes mono at the analyzer's rate instead of decoding stereo and downmixing in Swift. |
| Startup | Launch defers downloads' background-session reattach, account restore and stream-resolver prewarm to tasks after the first frame; artwork warming follows queue changes rather than a poll. |
| Artwork | A cover is decoded once per URL **and drawn size** with ImageIO downsampling, shared between concurrent requests, kept in an `NSCache` bounded to 20% of RAM (≤150 MB) plus a 100 MB disk cache, and warmed for the next queue entries. |
| SwiftUI | Every body that reads a `@Perceptible` model is wrapped in `WithPerceptionTracking`; settings/queue observers are coalesced by `ChangeTracker` rather than re-registered per body pass. |

The 13.5 MB model figure is the two deleted files in git; the ONNX Runtime static library was
tens of megabytes larger. The rest are implementation facts, not measured speed-ups.

---

## 4. CI

| Workflow | Job | Purpose |
|---|---|---|
| `ios16-build.yml` | `build-ipa` | Unsigned arm64 Release build, both IPAs, validation, artifact upload |
| `ios16-build.yml` | `automix-analysis` | Runs the Automix DSP/fallback tests on an iOS simulator |

`ios16-build.yml` runs on `macos-15` with Xcode 16.4 (required by `swift-perception` 1.6.0's
`swift-syntax < 602` constraint).

---

## 5. Verified results

Filled in from the workflow run on commit `74612e4` (see the run page for logs and artifacts).
The section is updated only with what the logs actually show.

- Package resolution: pending
- arm64 Release compilation: pending
- Automix DSP/fallback tests (simulator): pending
- Full IPA (`BitChord-1.0.2-9.ipa`): pending
- No-ext IPA (`BitChord-noext-1.0.2-9.ipa`): pending

---

## 6. Not verified

- Installation and launch on a physical iPhone 8 (iOS 16.7.16) via Sideloadly.
- Widget and Share extension on a real device.
- Long-run playback, networking and audio behaviour on hardware.

These need the device; compile- and simulator-success is not treated as device proof.

---

## 7. History note

The two upstream commits `42f6594` and `bd665de` are preserved. No reset, revert, or rerun of the
original migration scripts was performed. Corrective work after them:
`095f992`, `de1233b`, `2ac2a30`, `0970dd1`, `f3faead`, `1d2e3cc`, `e711e36`, `d00c4bc`,
`6cea402`, `0017109`, `74612e4`.
