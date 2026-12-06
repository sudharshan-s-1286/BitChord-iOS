# Fix remaining onGeometryChange calls in specific files
# Pattern: .onGeometryChange(for: T.self, of: { expr }) { value in body }
# Replace with: .background(GeometryReader { geo in Color.clear.onAppear { }.onChange(of:) { } })

function Fix-File($path) {
    $content = Get-Content $path -Raw
    if (-not $content.Contains('onGeometryChange')) { return }
    $original = $content

    # Pattern: .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("detail")).minY }) { minY in
    $content = $content -replace '\.onGeometryChange\(for: CGFloat\.self, of: \{ \$0\.frame\(in: \.named\("detail"\)\)\.minY \}\) \{ minY in', '.background(GeometryReader { geo in Color.clear.onAppear { minY = geo.frame(in: .named("detail")).minY }.onChange(of: geo.frame(in: .named("detail")).minY) { minY = $0 } })'

    # Pattern: .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .named("artist")).minY }) { minY in
    $content = $content -replace '\.onGeometryChange\(for: CGFloat\.self, of: \{ \$0\.frame\(in: \.named\("artist"\)\)\.minY \}\) \{ minY in', '.background(GeometryReader { geo in Color.clear.onAppear { minY = geo.frame(in: .named("artist")).minY }.onChange(of: geo.frame(in: .named("artist")).minY) { minY = $0 } })'

    # Pattern: .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { viewHeight = $0 }
    $content = $content -replace '\.onGeometryChange\(for: CGFloat\.self, of: \{ \$0\.size\.height \}\) \{ viewHeight = \$0 \}', '.background(GeometryReader { geo in Color.clear.onAppear { viewHeight = geo.size.height }.onChange(of: geo.size.height) { viewHeight = $0 } })'

    # Pattern: .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: ...).minY }) { ... }
    # Generic version for lyrics panel
    $content = $content -replace '\.onGeometryChange\(for: CGFloat\.self, of: \{ \$0\.frame\(in: ([^)]+)\)\.minY \}\) \{ ([^i][^ ]+) in', '.background(GeometryReader { geo in Color.clear.onAppear { $2 = geo.frame(in: $1).minY }.onChange(of: geo.frame(in: $1).minY) { $2 = $0 } })'

    # Pattern: .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { rect in
    $content = $content -replace '\.onGeometryChange\(for: CGRect\.self, of: \{ \$0\.frame\(in: \.global\) \}\) \{ rect in', '.background(GeometryReader { geo in Color.clear.onAppear { rect = geo.frame(in: .global) }.onChange(of: geo.frame(in: .global)) { rect = $0 } })'

    if ($content -ne $original) {
        Set-Content $path $content -NoNewline
        Write-Host "Fixed: $(Split-Path $path -Leaf)"
    } else {
        Write-Host "No change: $(Split-Path $path -Leaf)"
    }
}

Fix-File 'App\BitChord\Features\Collections\AlbumPlaylistScreen.swift'
Fix-File 'App\BitChord\Features\Collections\ArtistScreen.swift'
Fix-File 'App\BitChord\Features\Lyrics\LyricsPanel.swift'
Fix-File 'App\BitChord\Features\NowPlaying\PlayerDock.swift'
Write-Host 'Done'
