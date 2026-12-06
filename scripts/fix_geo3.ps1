$ErrorActionPreference = 'Stop'

# AlbumPlaylistScreen.swift
$p = 'App\BitChord\Features\Collections\AlbumPlaylistScreen.swift'
$c = Get-Content $p -Raw
$old = '        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("detail")).minY }) { minY in' + "`r`n" + '            guard artHeight > 0 else { return }             let now = -minY > artHeight - 40'
$new = '        .background(GeometryReader { geo in Color.clear.onAppear { let minY = geo.frame(in: .named("detail")).minY; guard artHeight > 0 else { return }; let now = -minY > artHeight - 40' + "`r`n" + '            guard artHeight > 0 else { return }             let now = -minY > artHeight - 40'
if ($c.Contains('onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("detail")).minY })')) {
    $c = $c -replace [regex]::Escape('        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("detail")).minY }) { minY in'), '        .background(GeometryReader { geo in Color.clear.onAppear { let v = geo.frame(in: .named("detail")).minY; guard artHeight > 0 else { return }; let now = -v > artHeight - 40; if now != headerCollapsed { headerCollapsed = now } }.onChange(of: geo.frame(in: .named("detail")).minY) { minY in guard artHeight > 0 else { return }; let now = -minY > artHeight - 40; if now != headerCollapsed { headerCollapsed = now } } })'
    # Remove the old body lines that followed
    $c = $c -replace [regex]::Escape('            guard artHeight > 0 else { return }             let now = -minY > artHeight - 40'), ''
    Set-Content $p $c -NoNewline
    Write-Host "Fixed AlbumPlaylistScreen"
} else { Write-Host "Pattern not found in AlbumPlaylistScreen" }

# ArtistScreen.swift
$p = 'App\BitChord\Features\Collections\ArtistScreen.swift'
$c = Get-Content $p -Raw
if ($c.Contains('onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("artist")).minY })')) {
    $c = $c -replace [regex]::Escape('        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("artist")).minY }) { minY in'), '        .background(GeometryReader { geo in Color.clear.onAppear { let v = geo.frame(in: .named("artist")).minY; guard artHeight > 0 else { return }; let now = -v > artHeight - 40; if now != headerCollapsed { headerCollapsed = now } }.onChange(of: geo.frame(in: .named("artist")).minY) { minY in guard artHeight > 0 else { return }; let now = -minY > artHeight - 40; if now != headerCollapsed { headerCollapsed = now } } })'
    $c = $c -replace [regex]::Escape('            guard artHeight > 0 else { return }             let now = -minY > artHeight - 40'), ''
    Set-Content $p $c -NoNewline
    Write-Host "Fixed ArtistScreen"
} else { Write-Host "Pattern not found in ArtistScreen" }

# LyricsPanel.swift - rowTops
$p = 'App\BitChord\Features\Lyrics\LyricsPanel.swift'
$c = Get-Content $p -Raw
$c = $c -replace [regex]::Escape('                            .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named(Self.space)).minY }) { rowTops.tops[index] = $0 }'), '                            .background(GeometryReader { geo in Color.clear.onAppear { rowTops.tops[index] = geo.frame(in: .named(Self.space)).minY }.onChange(of: geo.frame(in: .named(Self.space)).minY) { rowTops.tops[index] = $0 } })'
# LyricsPanel.swift - viewportHeight
$c = $c -replace [regex]::Escape('            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { viewportHeight = $0 }'), '            .background(GeometryReader { geo in Color.clear.onAppear { viewportHeight = geo.size.height }.onChange(of: geo.size.height) { viewportHeight = $0 } })'
Set-Content $p $c -NoNewline
Write-Host "Fixed LyricsPanel"

# PlayerDock.swift
$p = 'App\BitChord\Features\NowPlaying\PlayerDock.swift'
$c = Get-Content $p -Raw
$c = $c -replace [regex]::Escape('                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { dock.probeShown[shape.role] = $0 }'), '                .background(GeometryReader { geo in Color.clear.onAppear { dock.probeShown[shape.role] = geo.frame(in: .global) }.onChange(of: geo.frame(in: .global)) { dock.probeShown[shape.role] = $0 } })'
Set-Content $p $c -NoNewline
Write-Host "Fixed PlayerDock"

Write-Host "All done"
