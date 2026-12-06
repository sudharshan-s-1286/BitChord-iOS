# BitChord iOS 16 – Build and Install Guide

Target device: iPhone 8, iOS 16.7.x  
Branch: `ios16.7-compat`  
Bundle ID: `app.personal.bitchord.ios`

---

## 1. Repository Changes

| File | Change |
|------|--------|
| `BitChordKit/Package.swift` | Deployment target lowered to `.iOS(.v16)`; `swift-perception` added |
| `App/BitChord.xcodeproj/project.pbxproj` | `IPHONEOS_DEPLOYMENT_TARGET` changed from `17.0` to `16.0`; Perception framework linked |
| `App/BitChord/Support/iOS16Compat.swift` | Shims for `contentMargins`, `scrollBounceBehavior`, `safeAreaPadding` |
| `App/BitChord/Support/BindableShim.swift` | `@Bindable` via `Perception.Bindable` on iOS 16 |
| `App/BitChord/Support/ObservableShim.swift` | Perception import for `@Observable` back-deployment |
| `App/BitChord/Support/SymbolEffectShim.swift` | `symbolEffect` / `contentTransition(.symbolEffect)` guards |
| `App/BitChord/Components/StateViews.swift` | `ContentUnavailableView` (iOS 17) replaced with custom `UnavailableContent` |
| `App/BitChord/Components/MiniPlayer.swift` | `onGeometryChange` → `GeometryReader` background |
| `App/BitChord/Navigation/RootTabView.swift` | `onGeometryChange` → `GeometryReader`; `onChange` two-param → one-param |
| `App/BitChord/App/RootView.swift` | `onChange` two-param → one-param |
| `App/BitChord/Features/NowPlaying/NowPlayingScreen.swift` | All `onChange(of:initial:)` and two-param `onChange` fixed; `onGeometryChange` replaced |
| `App/BitChord/Features/NowPlaying/PlayerBackdrop.swift` | `onChange(of:initial:)` fixed |
| `App/BitChord/Features/Collections/DetailComponents.swift` | `onGeometryChange` → `GeometryReader` |
| `App/BitChord/Features/Social/ListenTogetherSheets.swift` | `onGeometryChange` → `GeometryReader` |
| `App/BitChord/Features/Lyrics/LyricsPanel.swift` | `onGeometryChange` → `GeometryReader`; `onChange` fixed |
| `App/BitChord/Features/NowPlaying/PlayerDock.swift` | `onGeometryChange` → `GeometryReader` |
| `App/BitChord/Features/Collections/AlbumPlaylistScreen.swift` | `onGeometryChange` → `GeometryReader` |
| `App/BitChord/Features/Collections/ArtistScreen.swift` | `onGeometryChange` → `GeometryReader` |
| `App/Shared/WidgetViews.swift` | `Button(intent:)` guarded with `#available(iOS 17.0, *)` |
| `App/BitChord/Intents/PlayMusicIntents.swift` | `AppShortcutsProvider` guarded with `@available(iOS 16.4, *)` |
| All feature Swift files | `onChange(of:) { _, new in }` → `{ new in }`; `.spring(duration:)` → `.spring(response:dampingFraction:)` |
| `.github/workflows/ios16-build.yml` | New CI workflow producing unsigned IPA |

---

## 2. iOS 16 Compatibility Fixes

### Observation Framework (`@Observable`, `@Bindable`)
- **Problem**: `@Observable` macro and `@Bindable` property wrapper are iOS 17+.
- **Fix**: Added `swift-perception` package (Point-Free). Provides `@Perceptible` / `Perception.Bindable` as drop-in replacements. `BindableShim.swift` re-exports `Perception.Bindable` as `Bindable` for iOS 16.

### `onGeometryChange(for:of:)` (iOS 17+)
- **Fix**: Replaced with `GeometryReader` inside a `.background()` modifier, using `.onAppear` + `.onChange(of:)` to report the measured value.

### `onChange(of:) { _, newValue in }` two-parameter form (iOS 17+)
- **Fix**: Changed to single-parameter form `{ newValue in }` throughout.

### `onChange(of:initial:)` (iOS 17+)
- **Fix**: Split into `.onAppear { }` + `.onChange(of:) { }` pair.

### `ContentUnavailableView` (iOS 17+)
- **Fix**: Replaced with custom `UnavailableContent<Label, Description, Actions>` view in `StateViews.swift`.

### `.spring(duration:)` (iOS 17+)
- **Fix**: Replaced with `.spring(response:dampingFraction:)` equivalent.

### `symbolEffect(.variableColor.iterative, isActive:)` (iOS 17+)
- **Fix**: Wrapped in `#available(iOS 17.0, *)` via `variableColorEffect(isActive:)` shim.

### `contentTransition(.symbolEffect(.replace))` (iOS 17+)
- **Fix**: Falls back to `.contentTransition(.opacity)` on iOS 16 via `symbolReplaceTransition()` shim.

### `contentMargins(_:_:for:)` (iOS 17+)
- **Fix**: `contentMarginsCompat(_:_:)` shim uses native on iOS 17+, `.padding` on iOS 16.

### `scrollBounceBehavior(.basedOnSize)` (iOS 16.4+)
- **Fix**: `scrollBounceBasedOnSize()` shim — no-op on iOS 16.0–16.3.

### `safeAreaPadding(_:)` with `EdgeInsets` (iOS 16.4+)
- **Fix**: `safeAreaPaddingCompat(_:)` shim falls back to `.padding` on iOS 16.0–16.3.

### `Button(intent:)` interactive widgets (iOS 17+)
- **Fix**: Guarded with `#available(iOS 17.0, *)`. On iOS 16 widget buttons are non-interactive (tap opens the app).

### `AppShortcutsProvider` (iOS 16.4+)
- **Fix**: `@available(iOS 16.4, *)` annotation on `BitChordShortcuts`.

### MeshGradient (iOS 18+)
- **Already handled**: `PlayerBackdrop.swift` already had `if #available(iOS 18.0, *)` guard.

---

## 3. Dependency Changes

| Dependency | Before | After | Reason |
|-----------|--------|-------|--------|
| `swift-perception` | not present | `from: "1.3.5"` | `@Observable` backport for iOS 16 |
| `AMSMB2` | `from: "4.0.0"` | unchanged | Supports iOS 16 |
| `onnxruntime-swift-package-manager` | `exact: "1.24.2"` | unchanged | Supports iOS 16 |

---

## 4. Retained Features

All features listed in PORTING.md §2 are retained:
- YouTube Music search, browse, home feed, explore
- Song/album/artist/playlist pages
- Full playback engine (AVPlayer + AVAudioEngine)
- Queue, shuffle, repeat, autoplay
- Now Playing screen with artwork-driven backdrop
- Synced lyrics (line and word level) from 16 providers
- Lyrics offset, translation, share
- Library, playlists, history
- Downloads and offline playback
- SMB and WebDAV network library
- Equalizer, loudness normalization, skip silence, spatial audio
- Crossfade and Automix
- Sleep timer
- Canvas animated artwork
- Listen Together
- Scrobbling (Last.fm, ListenBrainz)
- Discord Rich Presence
- Replay statistics
- CarPlay (browse tree built; entitlement not included)
- Home Screen widgets (non-interactive on iOS 16; tap opens app)
- App Intents / Siri (iOS 16.4+ for App Shortcuts)

---

## 5. Features with Limitations on iOS 16

| Feature | Limitation |
|---------|-----------|
| Home Screen widget buttons | Non-interactive on iOS 16 (require iOS 17). Tap opens the app. |
| App Shortcuts (Siri phrases) | Require iOS 16.4+. Unavailable on iOS 16.0–16.3. |
| MeshGradient backdrop | Falls back to texture-based backdrop (already implemented). |
| symbolEffect animations | Static icons on iOS 16 (waveform, etc.). |
| scrollBounceBehavior | No bounce-based-on-size on iOS 16.0–16.3. |

---

## 6. GitHub Actions Setup

### Prerequisites
1. Fork `https://github.com/maanya145/BitChord-iOS` to your own GitHub account.
2. Push the `ios16.7-compat` branch to your fork:

```powershell
cd "D:\New folder\BitChord-iOS"
git remote add myfork https://github.com/YOUR_USERNAME/BitChord-iOS.git
git push myfork ios16.7-compat
```

3. In your fork on GitHub, go to **Settings → Actions → General** and ensure Actions are enabled.

### Trigger the Build
- Go to **Actions → iOS 16 Build – iPhone 8 IPA → Run workflow** and select `ios16.7-compat`.
- Or push any commit to `ios16.7-compat` — the workflow triggers automatically.

### Build Status
The workflow runs on `macos-15` with Xcode 16.4 (Swift 6.1). It:
- Resolves Swift packages including `swift-perception 1.6.0`
- Builds `Release` for `generic/platform=iOS` arm64 with `IPHONEOS_DEPLOYMENT_TARGET = 16.0`
- Produces two IPA artifacts: **full IPA** (app + widget + share extensions, with app group) and **no-extension IPA** (app only, for free‑team sideload)
- Validates bundle IDs, minimum OS, arm64 architecture, codesign validity, and app‑group entitlements
- Uploads both IPAs as GitHub Actions artifacts

The most recent successful run was `47621713671` — see the workflow run page for detailed logs.

---

## 7. Cloud Build Procedure

The workflow (`.github/workflows/ios16-build.yml`) does:

1. Checks out the repository on a `macos-15` runner (Xcode 16.4, Swift 6.1)
2. Selects Xcode 16.4 toolchain (fails fast if incompatible Xcode is selected — `swift-perception 1.x` requires `swift-syntax < 602`, satisfied by Xcode 16.4)
3. No longer patches bundle identifiers or app group — permanent IDs `app.personal.bitchord.ios` / `app.personal.bitchord.ios.widget` / `app.personal.bitchord.ios.share` / `group.app.personal.bitchord.ios` are used directly
4. Resolves Swift packages (cached, with retries)
5. Builds `Release` for `generic/platform=iOS` (arm64) with `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""`
6. Ad-hoc signs the `.app` bundle
7. Packages into two `.ipa` zips: **full IPA** and **no-extension IPA**
8. Validates the IPA files (zip structure, bundle ID, minimum OS version, architectures, entitlements, app-group presence)
9. Uploads both IPAs as GitHub Actions artifacts (retained 30 days)

Build time: approximately 2–3 minutes on a warm runner.

**Package permission**: The workflow now includes `packages: read` permission for SPM cache access.

---

## 7. Cloud Build Procedure

The workflow (`.github/workflows/ios16-build.yml`) does:

1. Checks out the repository on a `macos-14` runner (M1, Xcode 16.2).
2. Selects Xcode 16.2.
3. Patches bundle identifiers to `app.personal.bitchord.ios` and app group to `group.app.personal.bitchord.ios`.
4. Resolves Swift packages (cached).
5. Builds `Release` for `generic/platform=iOS` (arm64) with `CODE_SIGNING_ALLOWED=NO`.
6. Ad-hoc signs the `.app` bundle with `-` identity.
7. Packages into a `.ipa` zip.
8. Validates the IPA (zip structure, bundle ID, minimum OS version).
9. Uploads the IPA as a GitHub Actions artifact (retained 30 days).

Build time: approximately 25–45 minutes on a cold runner.

---

## 8. IPA Download Procedure

Two IPA artifacts are uploaded for each successful workflow run:

| Artifact | Contents | Purpose |
|---|---|---|
| **full-ipa** | Main app + Widget extension + Share extension + App Group `group.app.personal.bitchord.ios` | Full feature set; requires Apple Developer account for signing |
| **noext-ipa** | Main application only; Widget and Share extensions stripped; `STRIP_APP_GROUP=1`; no app-group entitlements | Free‑Personal‑Team sideload fallback; works without app group entitlements |

1. Go to your fork on GitHub.
2. Click **Actions** → select the completed **iOS 16 Build – iPhone 8 IPA** run.
3. Scroll to **Artifacts** at the bottom of the run page.
4. Click `full-ipa` or `noext-ipa` to download the respective `.zip` file.

### Extracting and renaming

The downloaded file is a `.zip` archive. To get the IPA:

**For the full IPA:**
```
Rename-Item "BitChord-ios16-*-full.zip" "BitChord-ios16-full.ipa"
```

**For the no-extension IPA:**
```
Rename-Item "BitChord-ios16-*-noext.zip" "BitChord-ios16-noext.ipa"
```

Or unzip and re‑zip as `.ipa` (see package format requirements).

---

## 9. Sideloadly Installation on iPhone 8

### Requirements
- Windows PC with [Sideloadly](https://sideloadly.io/) installed (free).
- Apple ID (free — no paid developer membership needed).
- iPhone 8 on iOS 16.7.x connected via USB.
- iTunes or Apple Devices app installed (for drivers).

### Full IPA Installation
1. **Connect iPhone 8** to the PC via USB. Trust the computer on the iPhone if prompted.
2. **Open Sideloadly**.
3. **Drag the full IPA** onto the Sideloadly window, or click the IPA icon and browse to it.
4. **Enter your Apple ID** in the account field. Sideloadly signs the app locally.
5. Click **Start**. Sideloadly will sign and install the IPA on the iPhone.
6. On the iPhone, go to **Settings → General → VPN & Device Management**. Find your Apple ID under **Developer App** and tap **Trust "your@email.com"**.
7. Open **BitChord** from the Home Screen.

### No‑Extension IPA Installation (Free Team Fallback)
The no‑extension IPA is the viable install option for a free Apple ID (Personal Team), because it does not carry the `group.app.personal.bitchord.ios` app‑group entitlement that free teams cannot provision.

1. **Connect iPhone 8** to the PC via USB. Trust the computer on the iPhone if prompted.
2. **Open Sideloadly**.
3. **Drag the no‑extension IPA** onto the Sideloadly window, or click the IPA icon and browse to it.
4. **Enter your Apple ID** in the account field. Sideloadly signs the app locally.
5. Click **Start**. Sideloadly will sign and install the IPA on the iPhone.
6. On the iPhone, go to **Settings → General → VPN & Device Management**. Find your Apple ID under **Developer App** and tap **Trust "your@email.com"**.
7. Open **BitChord** from the Home Screen.

**Note**: The no‑extension IPA does not have widget or share extension support. Core playback, lyrics, and all main app features are preserved. Widget and share features require the full IPA with an Apple Developer account.

### Developer Mode
iPhone 8 on iOS 16 does **not** require Developer Mode (introduced in iOS 16 for newer devices). No extra steps needed.

---

## 10. Seven‑Day Refresh Procedure

Free Apple ID provisioning profiles expire after **7 days**.

When BitChord shows "Unable to verify app" or won't open:
1. Connect iPhone 8 to PC.
2. Open Sideloadly.
3. Re-install the same IPA (or the latest from GitHub Actions).
4. Trust the profile again in Settings if prompted.

**Tip**: Set a calendar reminder every 6 days.

### Free Personal Team Limitations

| Limitation | Detail |
|---|---|
| Profile expiry | 7 days — must reinstall |
| App limit | 3 apps per Apple ID at a time |
| **App Groups** | **Not supported** — noext IPA ships without `group.app.personal.bitchord.ios`; full IPA carries it but free teams cannot provision it |
| Push notifications | Not available without paid membership |
| CarPlay entitlement | Requires paid membership + Apple approval |
| Siri capability | Requires paid membership |
| iCloud entitlements | Not available |

---

## 11. Troubleshooting

### Build fails: "No such module 'Perception'"
- Ensure `swift-perception` resolved correctly. Re-run the workflow; the package cache may be stale.
- Check `BitChordKit/Package.swift` has the `swift-perception` dependency.

### Build fails: "IPHONEOS_DEPLOYMENT_TARGET mismatch"
- Verify `project.pbxproj` has `IPHONEOS_DEPLOYMENT_TARGET = 16.0` (not 17.0).
- Run: `grep IPHONEOS_DEPLOYMENT_TARGET App/BitChord.xcodeproj/project.pbxproj`

### Build fails: "@Observable requires iOS 17"
- The `swift-perception` package must be linked to the App target.
- Check `project.pbxproj` has the Perception product dependency added.

### Build fails: "Signing identity not found"
- The workflow uses `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""` for unsigned IPA.
- Ensure no Apple signing credentials are configured in the workflow.

### Sideloadly: "An error occurred installing the requested application"
- Ensure iTunes / Apple Devices is installed and the iPhone is trusted.
- Try a different USB cable or port.
- Restart both the iPhone and Sideloadly.

### App crashes on launch
- Check the device console in Xcode Organizer or via `idevicesyslog` for the crash reason.
- Most likely cause: a remaining iOS 17-only API call. File an issue with the crash log.

### Widgets show no controls (just artwork)
- Expected on iOS 16 with the no‑extension IPA. Interactive widget buttons require iOS 17. Tap the widget to open the app.

### "Untrusted Developer" after 7 days
- Go to Settings → General → VPN & Device Management → trust your Apple ID again.
- If the profile is expired, reinstall via Sideloadly first.

### No‑extension IPA fails to install or shows missing entitlements
- This is expected for free‑team installs — the no‑ext IPA is built without app‑group entitlements.
- Use the full IPA if you have an Apple Developer account, or accept the limited feature set of the no‑ext IPA.

---

## 12. Exact PowerShell Commands

```powershell
# Clone (already done)
git clone https://github.com/maanya145/BitChord-iOS "D:\New folder\BitChord-iOS"
cd "D:\New folder\BitChord-iOS"

# Check current branch
git branch

# Add your fork remote (replace YOUR_USERNAME)
git remote add myfork https://github.com/YOUR_USERNAME/BitChord-iOS.git

# Push the ios16.7-compat branch to your fork
git push myfork ios16.7-compat

# After downloading the IPA from GitHub Actions artifacts:
# Full IPA (with widget/share extensions, requires Apple Developer account)
Rename-Item "$env:USERPROFILE\Downloads\BitChord-ios16-*-full.zip" "BitChord-ios16-full.ipa"

# No‑extension IPA (free‑team sideload fallback, no app group entitlements)
Rename-Item "$env:USERPROFILE\Downloads\BitChord-ios16-*-noext.zip" "BitChord-ios16-noext.ipa"
```

---

## 9. Sideloadly Installation on iPhone 8

### Requirements
- Windows PC with [Sideloadly](https://sideloadly.io/) installed (free).
- Apple ID (free — no paid developer membership needed).
- iPhone 8 on iOS 16.7.x connected via USB.
- iTunes or Apple Devices app installed (for drivers).

### Steps

1. **Connect iPhone 8** to the PC via USB. Trust the computer on the iPhone if prompted.

2. **Open Sideloadly**.

3. **Drag the IPA** onto the Sideloadly window, or click the IPA icon and browse to it.

4. **Enter your Apple ID** in the account field. Sideloadly signs the app locally.

5. Click **Start**. Sideloadly will:
   - Sign the IPA with your Apple ID.
   - Install it on the iPhone.

6. On the iPhone, go to **Settings → General → VPN & Device Management**.
   Find your Apple ID under **Developer App** and tap **Trust "your@email.com"**.

7. Open **BitChord** from the Home Screen.

### Developer Mode
iPhone 8 on iOS 16 does **not** require Developer Mode (that was introduced in iOS 16 for newer devices). No extra steps needed.

---

## 10. Seven-Day Refresh Procedure

Free Apple ID provisioning profiles expire after **7 days**.

When BitChord shows "Unable to verify app" or won't open:

1. Connect iPhone 8 to PC.
2. Open Sideloadly.
3. Re-install the same IPA (or the latest from GitHub Actions).
4. Trust the profile again in Settings if prompted.

**Tip**: Set a calendar reminder every 6 days.

### Free Personal Team Limitations

| Limitation | Detail |
|-----------|--------|
| Profile expiry | 7 days — must reinstall |
| App limit | 3 apps per Apple ID at a time |
| App Groups | Supported (widget and share extension share data with the app) |
| Push notifications | Not available without paid membership |
| CarPlay entitlement | Requires paid membership + Apple approval |
| Siri capability | Requires paid membership |
| iCloud entitlements | Not available |

---

## 11. Troubleshooting

### Build fails: "No such module 'Perception'"
- Ensure `swift-perception` resolved correctly. Re-run the workflow; the package cache may be stale.
- Check `BitChordKit/Package.swift` has the `swift-perception` dependency.

### Build fails: "IPHONEOS_DEPLOYMENT_TARGET mismatch"
- Verify `project.pbxproj` has `IPHONEOS_DEPLOYMENT_TARGET = 16.0` (not 17.0).
- Run: `grep IPHONEOS_DEPLOYMENT_TARGET App/BitChord.xcodeproj/project.pbxproj`

### Build fails: "@Observable requires iOS 17"
- The `swift-perception` package must be linked to the App target.
- Check `project.pbxproj` has the Perception product dependency added.

### Sideloadly: "An error occurred installing the requested application"
- Ensure iTunes / Apple Devices is installed and the iPhone is trusted.
- Try a different USB cable or port.
- Restart both the iPhone and Sideloadly.

### App crashes on launch
- Check the device console in Xcode Organizer or via `idevicesyslog` for the crash reason.
- Most likely cause: a remaining iOS 17-only API call. File an issue with the crash log.

### Widgets show no controls (just artwork)
- Expected on iOS 16. Interactive widget buttons require iOS 17. Tap the widget to open the app.

### "Untrusted Developer" after 7 days
- Go to Settings → General → VPN & Device Management → trust your Apple ID again.
- If the profile is expired, reinstall via Sideloadly first.

---

## 12. Exact PowerShell Commands

```powershell
# Clone (already done)
git clone https://github.com/maanya145/BitChord-iOS "D:\New folder\BitChord-iOS"
cd "D:\New folder\BitChord-iOS"

# Check current branch
git branch

# Add your fork remote (replace YOUR_USERNAME)
git remote add myfork https://github.com/YOUR_USERNAME/BitChord-iOS.git

# Push the ios16 branch to your fork
git push myfork ios16.7-compat

# After downloading the IPA from GitHub Actions artifacts:
# (If it downloads as a .zip)
Rename-Item "$env:USERPROFILE\Downloads\BitChord-ios16-*.zip" "BitChord-ios16.ipa"
```
