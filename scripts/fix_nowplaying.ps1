$file = 'App\BitChord\Features\NowPlaying\NowPlayingScreen.swift'
$content = Get-Content $file -Raw

$content = $content -replace '\.onChange\(of: router\.sheet\) \{ _, sheet in', '.onChange(of: router.sheet) { sheet in'
$content = $content -replace '\.onChange\(of: lyricsShare\.request\?\.id\) \{', '.onChange(of: lyricsShare.request?.id) { _ in'
$content = $content -replace '\.onChange\(of: ObjectIdentifier\(app\.currentLyrics\), initial: true\) \{', ".onAppear {`n            model.attachLyrics(app.currentLyrics)`n        }`n        .onChange(of: ObjectIdentifier(app.currentLyrics)) { _ in"
$content = $content -replace '\.onChange\(of: player\.currentSong\?\.id\) \{', '.onChange(of: player.currentSong?.id) { _ in'
$content = $content -replace '\.onChange\(of: player\.currentStream, initial: true\) \{ _, stream in', ".onAppear {`n            model.streamDidChange(player.currentStream, entry: player.currentSong?.queueEntryId)`n        }`n        .onChange(of: player.currentStream) { stream in"
$content = $content -replace '\.onChange\(of: model\.panes\.lyricsOpen, initial: true\) \{ _, open in', ".onAppear {`n            UIApplication.shared.isIdleTimerDisabled = model.panes.lyricsOpen`n        }`n        .onChange(of: model.panes.lyricsOpen) { open in"
$content = $content -replace '\.onChange\(of: heroMode, initial: true\) \{ _, now in', ".onAppear {`n            router.nowPlaying.reportBanner(heroMode)`n        }`n        .onChange(of: heroMode) { now in"
$content = $content -replace '\.onChange\(of: router\.nowPlaying\.isMoving\) \{ _, moving in', '.onChange(of: router.nowPlaying.isMoving) { moving in'
$content = $content -replace '\.onChange\(of: artworkDragging\) \{ _, now in', '.onChange(of: artworkDragging) { now in'
$content = $content -replace '\.onChange\(of: dismissDragging\) \{ _, now in', '.onChange(of: dismissDragging) { now in'
$content = $content -replace '\.onChange\(of: model\.artwork\.loaded, initial: true\) \{ _, loaded in', ".onAppear {`n            model.hero.settle(artworkLoaded: model.artwork.loaded, canvasRendered: model.canvas.rendered)`n        }`n        .onChange(of: model.artwork.loaded) { loaded in"
$content = $content -replace '\.onChange\(of: model\.canvas\.rendered, initial: true\) \{ _, rendered in', '.onChange(of: model.canvas.rendered) { rendered in'

Set-Content $file $content -NoNewline
Write-Host 'Done'
