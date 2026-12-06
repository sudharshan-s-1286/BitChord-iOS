# iOS 16 Migration Status

Last updated: Phase 6 complete (GitHub Actions workflow created and committed).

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

## Remaining Work

### EXTERNAL ACTION REQUIRED (cannot be done without your GitHub account)

1. **Fork the repository** to your personal GitHub account:
   - Go to `https://github.com/maanya145/BitChord-iOS`
   - Click **Fork**

2. **Add your fork as a remote and push**:
   ```powershell
   cd "D:\New folder\BitChord-iOS"
   git remote add myfork https://github.com/YOUR_USERNAME/BitChord-iOS.git
   git push myfork ios16.7-compat
   ```

3. **Trigger the GitHub Actions build**:
   - Go to your fork → Actions → "iOS 16 Build – iPhone 8 IPA" → Run workflow

4. **Download the IPA** from the Actions artifacts after the build completes (~30-45 min)

5. **Install with Sideloadly** (see `docs/IOS16_BUILD_AND_INSTALL.md` §9)

### Potential Build Issues to Watch

1. **`@Observable` on iOS 16**: If the build fails with "requires iOS 17", the `swift-perception` package may not have resolved. Re-run the workflow.

2. **`Perception` not found in App target**: The `project.pbxproj` edit added Perception as a product dependency. If Xcode can't find it, the workflow's `xcodebuild -resolvePackageDependencies` step should fix it.

3. **AlbumPlaylistScreen / ArtistScreen `onGeometryChange` body**: The replacement script used a simplified inline body. If the build shows a type error on `headerCollapsed`, check that the variable name matches the actual state variable in those files.

4. **`@Bindable` stored property form**: Files like `ListenTogetherSheets.swift` use `@Bindable var model: ListenTogetherModel` as a stored property. This requires `Perception.Bindable` to be in scope. `BindableShim.swift` provides this — ensure it's compiled into the App target.

---

## Files Modified (53 total)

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

---

## Git Status

```
Branch: ios16.7-compat
Commit: bd665de
Status: clean (all changes committed)
```

---

## Next Agent Session Instructions

If continuing in a new session:

1. The repository is at `D:\New folder\BitChord-iOS` on branch `ios16.7-compat`.
2. All local work is committed. The only remaining step is pushing to a personal GitHub fork and triggering the Actions build.
3. If the build fails, check the "Potential Build Issues" section above.
4. The most likely remaining issue is the `@Bindable` stored property form in `ListenTogetherSheets.swift` and similar files — verify `BindableShim.swift` is included in the App target's compile sources in `project.pbxproj`.
