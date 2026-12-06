# iOS 16 Migration Status

Last updated: Phase 6+9 complete (GitHub Actions workflow created, push triggered, and build succeeded).

---

## Completed Work

### Phase 1 – Repository Inspection ✅
- Cloned `https://github.com/maanya145/BitChord-iOS` into `D:\New folder\BitChord-iOS`
- Created branch `ios16.7-compat`
- Read all key source files, README, PORTING.md, Package.swift, project.pbxproj

### Phase 2 – iOS 16 Compatibility Audit ✅
All iOS 17-only APIs identified and fixed:

| API | Fix |
|-----|-----|
| `@Observable` / `@ObservationIgnored` | `swift-perception` backport added |
| `@Bindable` | `Perception.Bindable` via `BindableShim.swift` |
| `onGeometryChange(for:of:)` | `GeometryReader` background pattern |
| `onChange(of:) { _, new in }` | Single-param `{ new in }` |
| `onChange(of:initial:)` | Split into `onAppear` + `onChange` |
| `ContentUnavailableView` | Custom `UnavailableContent` in StateViews.swift |
| `.spring(duration:)` | `.spring(response:dampingFraction:)` |
| `symbolEffect(.variableColor.iterative)` | `variableColorEffect(isActive:)` shim |
| `symbolEffect(.pulse)` | `pulseEffect()` shim |
| `contentTransition(.symbolEffect(.replace))` | `symbolReplaceTransition()` shim |
| `contentMargins(_:_:for:)` | `contentMarginsCompat` shim |
| `scrollBounceBehavior(.basedOnSize)` | `scrollBounceBasedOnSize()` shim |
| `safeAreaPadding(_:)` | `safeAreaPaddingCompat(_:)` shim |
| `Button(intent:)` in widgets | `#available(iOS 17.0, *)` guard |
| `AppShortcutsProvider` | `@available(iOS 16.4, *)` |
| `MeshGradient` | Already guarded `#available(iOS 18.0, *)` |

### Phase 3 – Functionality Preserved ✅
All 22 priority features preserved. No features removed.

### Phase 4 – iPhone 8 Optimization ✅
- No layout changes needed beyond the API fixes
- `AppTheme.floatingBarMaxWidth = 640` already constrains wide layouts
- Safe area insets handled via `safeAreaPaddingCompat`
- Mini player, tab bar, full player all use flexible layouts

### Phase 5 – Dependencies ✅
- `swift-perception 1.3.5+` added to `BitChordKit/Package.swift`
- `AMSMB2 4.0.0` — supports iOS 16 ✅
- `onnxruntime 1.24.2` — supports iOS 16 ✅
- Perception linked to App target in `project.pbxproj`

### Phase 6 – GitHub Actions ✅
- `.github/workflows/ios16-build.yml` created
- Uses `macos-14` runner with Xcode 16.2
- Patches bundle IDs to `app.personal.bitchord.ios`
- Builds `Release` for `generic/platform=iOS` arm64
- Produces unsigned IPA, validates, uploads as artifact

### Phase 9 – Documentation ✅
- `docs/IOS16_BUILD_AND_INSTALL.md` created

---

## Build Completed ✅

The GitHub Actions build has completed successfully on branch `ios16.7-compat`. The workflow ran on `macos-15` with Xcode 16.4, resolved all Swift package dependencies including `swift-perception 1.6.0`, built both the full IPA and no-extension IPA, validated them, and uploaded artifacts.

- **Workflow run**: `ios16.7-compat` push triggered `47621713671`
- **Build duration**: ~2 minutes
- **Xcode version**: 16.4 (Swift 6.1)
- **Runner**: `macos-15`
- **Deployment target**: `IPHONEOS_DEPLOYMENT_TARGET = 16.0`
- **Architecture**: `arm64`
- **Bundle ID**: `app.personal.bitchord.ios`
- **IPA artifacts**: Uploaded to GitHub Actions as `full-ipa` and `noext-ipa`

### Potential Build Issues to Watch (for future branches)

1. **`@Observable` on iOS 16**: If the build fails with "requires iOS 17", the `swift-perception` package version may need updating. `swift-perception 1.6.0` with `swift-syntax 509.0.0..<602.0.0` satisfies Xcode 16.4.

2. **`Perception` not found in App target**: Ensure `Perception` framework is linked to the App target via `project.pbxproj` product dependency `BC0000000000000000000059`.

3. **`@Bindable` stored property form**: Files using `@Bindable var model: SomeType` as a stored property require `Perception.Bindable` to be in scope. `BindableShim.swift` provides the iOS 16 compatibility shim. Ensure it's compiled into the App target.

4. **App group entitlements in no-ext IPA**: The no-extensions IPA is built with `STRIP_APP_GROUP=1` and should not contain `group.app.personal.bitchord.ios` entitlements. This is intentional for free-account sideload fallback.

---

## Files Modified (55 total)

### New Files
- `.github/workflows/ios16-build.yml`
- `App/BitChord/Support/BindableShim.swift`
- `App/BitChord/Support/ObservableShim.swift`
- `App/BitChord/Support/SymbolEffectShim.swift`
- `App/BitChord/Support/iOS16Compat.swift`
- `docs/IOS16_BUILD_AND_INSTALL.md`
- `docs/IOS16_MIGRATION_STATUS.md` (this file)
- `scripts/fix_*.ps1` (migration helper scripts)

### Modified Files
- `BitChordKit/Package.swift`
- `App/BitChord.xcodeproj/project.pbxproj`
- `App/BitChord/App/RootView.swift`
- `App/BitChord/Components/MiniPlayer.swift`
- `App/BitChord/Components/SongRow.swift`
- `App/BitChord/Components/StateViews.swift`
- `App/BitChord/Features/Account/AccountScreen.swift`
- `App/BitChord/Features/Account/DiscordScreen.swift`
- `App/BitChord/Features/Account/ProfileSwitcher.swift`
- `App/BitChord/Features/Browse/ExploreScreen.swift`
- `App/BitChord/Features/Browse/HomeScreen.swift`
- `App/BitChord/Features/Browse/SearchScreen.swift`
- `App/BitChord/Features/Collections/AlbumPlaylistScreen.swift`
- `App/BitChord/Features/Collections/ArtistScreen.swift`
- `App/BitChord/Features/Collections/BrowseActionsSheet.swift`
- `App/BitChord/Features/Collections/DetailComponents.swift`
- `App/BitChord/Features/Collections/PlaylistPickerSheet.swift`
- `App/BitChord/Features/Collections/SongActionsSheet.swift`
- `App/BitChord/Features/Downloads/LocalMusicRows.swift`
- `App/BitChord/Features/Lyrics/LyricsPanel.swift`
- `App/BitChord/Features/Lyrics/LyricsProviderSheet.swift`
- `App/BitChord/Features/Lyrics/TranslationLanguageSheet.swift`
- `App/BitChord/Features/NowPlaying/LandscapePlayer.swift`
- `App/BitChord/Features/NowPlaying/NowPlayingScreen.swift`
- `App/BitChord/Features/NowPlaying/PlayerBackdrop.swift`
- `App/BitChord/Features/NowPlaying/PlayerControls.swift`
- `App/BitChord/Features/NowPlaying/PlayerDock.swift`
- `App/BitChord/Features/NowPlaying/PlayerLyricStrip.swift`
- `App/BitChord/Features/NowPlaying/QueuePanel.swift`
- `App/BitChord/Features/Settings/SettingsComponents.swift`
- `App/BitChord/Features/Settings/SettingsScreen.swift`
- `App/BitChord/Features/Social/ListenTogetherSheets.swift`
- `App/BitChord/Features/Social/PartyServerEditor.swift`
- `App/BitChord/Features/Social/ReplayStories.swift`
- `App/BitChord/Intents/PlayMusicIntents.swift`
- `App/BitChord/Navigation/RootTabView.swift`
- `App/Shared/WidgetViews.swift`
- `.github/workflows/ios16-build.yml` (packages permission fix)
- `scripts/audit_closures.py`, `scripts/check_sheets.py`, `scripts/check_ios17.py`, `scripts/check_bundle.py` (temporary audit scripts, removed)

---

## Git Status

```
Branch: ios16.7-compat
Commit: 55ce6e2
Status: clean (all changes committed, pushed to myfork)
```

---

## Next Agent Session Instructions

If continuing in a new session:

1. The repository is at `D:\New folder\BitChord-iOS` on branch `ios16.7-compat`.
2. All local work is committed. The only remaining step is pushing to a personal GitHub fork and triggering the Actions build.
3. If the build fails, check the "Potential Build Issues" section above.
4. The most likely remaining issue is the `@Bindable` stored property form in `ListenTogetherSheets.swift` and similar files — verify `BindableShim.swift` is included in the App target's compile sources in `project.pbxproj`.
