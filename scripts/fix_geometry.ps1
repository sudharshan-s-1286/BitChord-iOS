$file = 'App\BitChord\Features\NowPlaying\NowPlayingScreen.swift'
$content = Get-Content $file -Raw

# Replace onGeometryChange for deck height (line ~333)
$old1 = '                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in' + "`r`n" + '                            let base = (height - spread).rounded()' + "`r`n" + '                            if abs(base - deckBase) > 0.5 { deckBase = base }' + "`r`n" + '                        }'
$new1 = '                        .background(' + "`r`n" + '                            GeometryReader { geo in' + "`r`n" + '                                Color.clear' + "`r`n" + '                                    .onAppear {' + "`r`n" + '                                        let base = (geo.size.height - spread).rounded()' + "`r`n" + '                                        if abs(base - deckBase) > 0.5 { deckBase = base }' + "`r`n" + '                                    }' + "`r`n" + '                                    .onChange(of: geo.size.height) { height in' + "`r`n" + '                                        let base = (height - spread).rounded()' + "`r`n" + '                                        if abs(base - deckBase) > 0.5 { deckBase = base }' + "`r`n" + '                                    }' + "`r`n" + '                            }' + "`r`n" + '                        )'

# Replace onGeometryChange for sleeve frame (line ~509)
$old2 = '            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) { frame in' + "`r`n" + '                if frame != sleeveFrame { sleeveFrame = frame }' + "`r`n" + '            }'
$new2 = '            .background(' + "`r`n" + '                GeometryReader { geo in' + "`r`n" + '                    Color.clear' + "`r`n" + '                        .onAppear {' + "`r`n" + '                            let frame = geo.frame(in: .named(Self.space))' + "`r`n" + '                            if frame != sleeveFrame { sleeveFrame = frame }' + "`r`n" + '                        }' + "`r`n" + '                        .onChange(of: geo.frame(in: .named(Self.space))) { frame in' + "`r`n" + '                            if frame != sleeveFrame { sleeveFrame = frame }' + "`r`n" + '                        }' + "`r`n" + '                }' + "`r`n" + '            )'

if ($content.Contains($old1)) {
    $content = $content.Replace($old1, $new1)
    Write-Host 'Replaced deck height onGeometryChange'
} else {
    Write-Host 'WARNING: deck height pattern not found'
}

if ($content.Contains($old2)) {
    $content = $content.Replace($old2, $new2)
    Write-Host 'Replaced sleeve frame onGeometryChange'
} else {
    Write-Host 'WARNING: sleeve frame pattern not found'
}

Set-Content $file $content -NoNewline
Write-Host 'Done'
