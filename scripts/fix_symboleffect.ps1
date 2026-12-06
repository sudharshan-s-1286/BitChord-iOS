$files = Get-ChildItem -Recurse -Filter '*.swift' -Path 'App' | Where-Object { $_.Name -notmatch 'Shim|Compat' }

foreach ($f in $files) {
    $c = Get-Content $f.FullName -Raw
    $orig = $c

    # .symbolEffect(.variableColor.iterative, isActive: X) -> .variableColorEffect(isActive: X)
    $c = $c -replace '\.symbolEffect\(\.variableColor\.iterative, isActive: ([^)]+)\)', '.variableColorEffect(isActive: $1)'

    # .symbolEffect(.pulse, options: .repeating) -> .pulseEffect()
    $c = $c -replace '\.symbolEffect\(\.pulse, options: \.repeating\)', '.pulseEffect()'

    # .contentTransition(.symbolEffect(.replace)) -> .symbolReplaceTransition()
    # But contentTransition itself is iOS 16+, only .symbolEffect(.replace) is 17+
    $c = $c -replace '\.contentTransition\(\.symbolEffect\(\.replace\)\)', '.symbolReplaceTransition()'

    if ($c -ne $orig) {
        Set-Content $f.FullName $c -NoNewline
        Write-Host "Fixed symbolEffect: $($f.Name)"
    }
}
Write-Host 'symbolEffect fixes done'
