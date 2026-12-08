# BitChord iOS 16 – Build and Install Guide

Target device: iPhone 8 (iPhone10,1 / 4.7-inch), iOS 16.7.x
Branch: `ios16.7-compat`
Bundle IDs: `app.personal.bitchord.ios`, `.widget`, `.share`
App group: `group.app.personal.bitchord.ios`
Deployment target: iOS 16.0, arm64

---

## 1. What this branch changes

| Area | Change |
|------|--------|
| Deployment target | `IPHONEOS_DEPLOYMENT_TARGET = 16.0` everywhere; `Package.swift` uses `.iOS(.v16)` |
| Observation | `@Observable` → `@Perceptible`, `@ObservationIgnored` → `@PerceptionIgnored`, `@Bindable` → `Perception.Bindable`, `withObservationTracking` → `withPerceptionTracking`, view bodies wrapped in `WithPerceptionTracking` (`swift-perception`) |
| iOS 17-only APIs | `onGeometryChange`, two-parameter `onChange`, `onChange(of:initial:)`, `ContentUnavailableView`, `.spring(duration:)`, symbol effects, `contentMargins`, `scrollBounceBehavior(.basedOnSize)`, `safeAreaPadding`, `Button(intent:)`, `AppShortcutsProvider` — all guarded or shimmed |
| Identifiers | Permanent `app.personal.bitchord.*` IDs and app group; the workflow no longer rewrites them |
| ONNX Runtime | Removed entirely: no binary target, bindings, models, sessions, spectrogram front ends, package pin, workflow or test plan. Automix analysis is DSP-only (see §4) |
| App icon | Xcode 16 cannot read the Icon Composer `.icon` bundles, so `scripts/render-appicons.py` renders them into legacy `AppIcon` + four alternate `.appiconset`s (13 opaque sizes each) |
| CI | `.github/workflows/ios16-build.yml` builds and validates both unsigned IPAs; a second job runs the Automix DSP/fallback tests on a simulator |
| Packaging | `scripts/make-ipa.sh` ad-hoc signs the bundle and can strip the extensions and/or the app-group entitlement; `scripts/verify-ipa.sh` asserts what a given IPA should contain |

No screens, features, or the Automix mix algorithm were removed or redesigned. The UI is the
Android BitChord design as ported, adapted for a 4.7-inch 16:9 screen.

---

## 2. iOS 16 compatibility notes

### Observation framework

`swift-perception` provides `@Perceptible`, `@PerceptionIgnored`, `Perception.Bindable`,
`withPerceptionTracking` and `WithPerceptionTracking` as back-deployable equivalents of the
iOS 17 Observation framework. These are the real macros, not aliases: any `@Observable` type
whose properties are read inside a SwiftUI `body` must be read inside `WithPerceptionTracking`,
or the view will not re-render. That is why every view body is wrapped.

`swift-perception` is pinned to **1.6.0**, the last 1.x release. It requires
`swift-syntax 509.0.0..<602.0.0`, which is why CI pins **Xcode 16.4** (Swift 6.1, swift-syntax 601).

### API fallbacks

| iOS 17+ API | iOS 16 behaviour |
|---|---|
| `onGeometryChange(for:of:)` | `GeometryReader` in a `.background`, reporting through `onAppear`/`onChange` |
| `onChange(of:) { old, new in }` | single-parameter closure |
| `onChange(of:initial:)` | `onAppear` + `onChange` pair |
| `ContentUnavailableView` | `UnavailableContent` in `StateViews.swift` |
| `.spring(duration:)` | `.spring(response:dampingFraction:)` |
| `symbolEffect(.variableColor.iterative)` | static icon on iOS 16 |
| `contentTransition(.symbolEffect(.replace))` | `.opacity` transition on iOS 16 |
| `contentMargins(_:_:for:)` | padding on iOS 16 |
| `scrollBounceBehavior(.basedOnSize)` | no-op on iOS 16.0–16.3 |
| `safeAreaPadding(_:)` | padding on iOS 16.0–16.3 |
| `Button(intent:)` in widgets | buttons are non-interactive on iOS 16; tapping opens the app |
| `AppShortcutsProvider` | available from iOS 16.4 |
| `MeshGradient` backdrop | guarded `#available(iOS 18.0, *)`; falls back to the texture backdrop |

---

## 3. Dependencies

| Dependency | Pin | Notes |
|---|---|---|
| `swift-perception` | `from: "1.3.5"`, resolved to `1.6.0` | Observation backport; needs Xcode 16.4 |
| `AMSMB2` | `from: "4.0.0"`, resolved to `4.0.3` | SMB shares; supports iOS 16 |

---

## 4. Automix analysis without ONNX

The ONNX Runtime path was removed. Automix now analyses tracks with the C++ DSP analyzer only:

- tempo and a beat grid from autocorrelation, downbeats, phrase boundaries
- key and key confidence
- vocal likelihood and a per-sample vocal-activity heuristic
- energy and low-band curves, audible start, content end, intro/outro, mix-in/mix-out anchors

No model file, session, spectrogram front end or inference call is compiled or shipped. A track
that yields no usable tempo is recorded as unanalysed; the transition policy then uses the lower
rungs of its ladder (beat-quantised anchors where the DSP grid supports it, otherwise a plain
equal-power crossfade). Playback never blocks waiting for analysis and never displays a fabricated
model result.

---

## 5. GitHub Actions

### Trigger

- Push to `ios16.7-compat`, or
- **Actions → iOS 16 Build – iPhone 8 IPA → Run workflow** (branch `ios16.7-compat`).

The runner is `macos-15` with Xcode 16.4. No Apple signing credentials are used or required.

### Jobs

**`build-ipa` – Build unsigned Release IPA (iOS 16 / arm64)**

1. Selects Xcode 16.4 and prints the SDK/Swift versions.
2. Asserts the permanent bundle IDs, app group, and `IPHONEOS_DEPLOYMENT_TARGET = 16.0`.
3. Resolves packages (cached, retried).
4. Builds `Release` for `generic/platform=iOS`, `ARCHS=arm64`, `CODE_SIGNING_ALLOWED=NO`.
5. Packages the **full IPA** (`BitChord-1.0.2-9.ipa`): app + widget + Share extension, with the
   app-group entitlement.
6. Packages the **no-extension IPA** (`BitChord-noext-1.0.2-9.ipa`): `STRIP_EXTENSIONS=1
   STRIP_APP_GROUP=1`; no `PlugIns`, no app-group entitlement.
7. Validates both: zip integrity, bundle ID, `MinimumOSVersion 16.0`, `arm64`, `codesign --verify
   --deep --strict`, and app-group presence/absence as expected.
8. Uploads both IPAs as artifacts (30 days).

**`automix-analysis` – Automix DSP analysis tests (iOS simulator)**

Builds and runs the `AutomixAnalysis` test plan on a simulator. It asserts that analysis without a
model runtime still produces a usable DSP estimate, that a head-only pass remains provisional until
the whole-track pass supersedes it, and that silence is recorded as no result rather than a
fabricated one. The job fails if the named cases did not execute and pass.

---

## 6. Downloading the IPAs

1. Open the fork → **Actions** → the completed **iOS 16 Build – iPhone 8 IPA** run.
2. Scroll to **Artifacts** and download `BitChord-1.0.2-9.ipa` (full) and/or
   `BitChord-noext-1.0.2-9.ipa`.
3. GitHub wraps each artifact in a zip. Extract it; the inner file is the `.ipa`.

---

## 7. Installing on the iPhone 8 with Sideloadly

Requirements: Windows PC, [Sideloadly](https://sideloadly.io/), a free Apple ID, iTunes or the
Apple Devices app for drivers, and the iPhone 8 on iOS 16.7.x connected over USB.

### Which IPA?

| IPA | Use when |
|---|---|
| `BitChord-1.0.2-9.ipa` (full) | Your signing account supports App Groups (paid developer account, or a Sideloadly-managed team that can provision them). Widget and Share extension work. |
| `BitChord-noext-1.0.2-9.ipa` | Free personal team. Free provisioning cannot carry an app group, so this build ships without it and without the extensions. Playback, lyrics, downloads, Automix and every main-app screen are intact. |

### Steps

1. Connect the iPhone 8 and trust the computer.
2. Open Sideloadly and drag the IPA in.
3. Enter your Apple ID.
4. Click **Start** and let it sign and install.
5. On the iPhone: **Settings → General → VPN & Device Management → Developer App** → trust your
   Apple ID.
6. Open **BitChord**.

iPhone 8 on iOS 16 does not need Developer Mode.

### Free personal team limits

| Limit | Detail |
|---|---|
| Profile lifetime | 7 days, then reinstall |
| Apps per Apple ID | 3 at a time |
| App Groups | Not supported — use the no-ext IPA |
| Push, CarPlay, Siri, iCloud entitlements | Not available |

Reinstall every ~6 days to avoid the "Unable to verify app" state.

---

## 8. Troubleshooting

**`No such module 'Perception'`** – the package did not resolve. Re-run the workflow; check
`BitChordKit/Package.swift` still depends on `swift-perception`.

**Package resolution fails** – re-run the workflow; check network access to GitHub and that
`BitChordKit/Package.swift` / `Package.resolved` name the expected `swift-perception` and `AMSMB2`
pins. There is no ONNX binary to fetch.

**`IPHONEOS_DEPLOYMENT_TARGET mismatch`** – `grep IPHONEOS_DEPLOYMENT_TARGET
App/BitChord.xcodeproj/project.pbxproj` must show 16.0 only.

**`Signing identity not found`** – the build must stay unsigned
(`CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""`); signing happens in
`make-ipa.sh` with the ad-hoc `-` identity.

**Sideloadly: "An error occurred installing the requested application"** – check the cable/port,
confirm iTunes/Apple Devices is installed, restart both ends. A free team cannot install the
full IPA (app group); use the no-ext IPA.

**App crashes on launch** – capture the crash log. The likely cause is a remaining iOS 17-only
API or a missing Observation re-render; both are fixed in this branch, so report the log.

**Automix unavailable** – Automix degrades gracefully: the DSP estimate is the only analysis path,
and playback continues with a plain crossfade when the evidence does not support more. If the
`automix-analysis` job is green, the DSP/fallback path works on the simulator.

---

## 9. What is verified, and what is not

Verified in CI (see the workflow run for the exact commit):

- Package resolution for `swift-perception` and `AMSMB2` only.
- arm64 Release compilation of the app, widget and Share extension.
- Automix DSP analysis and fallback tests on an iOS simulator.
- Both IPAs: structure, bundle IDs, `MinimumOSVersion 16.0`, arm64, ad-hoc signature, and the
  expected app-group presence/absence.

Not verified here:

- Installation and launch on a physical iPhone 8 running iOS 16.7.16 — that needs the device and
  Sideloadly.
- The widget and Share extension on a real device (full IPA only).
- Long-run playback, network, and audio behaviour on hardware.

---

## 10. Local commands

```powershell
cd "D:\New folder\BitChord-iOS"
git fetch myfork
git switch ios16.7-compat
git log --oneline -10
```

To rebuild locally on a Mac:

```bash
# full IPA
bash scripts/make-ipa.sh

# no-extension IPA for a free team
STRIP_EXTENSIONS=1 STRIP_APP_GROUP=1 IPA_SUFFIX=noext bash scripts/make-ipa.sh
```

Both write to `build/` and run `scripts/verify-ipa.sh` themselves.

To regenerate the legacy app icons after changing a `.icon` bundle (needs Pillow):

```bash
python3 scripts/render-appicons.py
```
