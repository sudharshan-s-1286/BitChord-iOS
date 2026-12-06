$files = Get-ChildItem -Recurse -Filter '*.swift' -Path 'App' | Where-Object { $_.Name -ne 'iOS16Compat.swift' }

foreach ($f in $files) {
    $c = Get-Content $f.FullName -Raw
    $orig = $c

    # contentMargins(.bottom, X, for: .scrollContent) -> contentMarginsCompat(.bottom, X)
    $c = $c -replace '\.contentMargins\(\.bottom, ([^,]+), for: \.scrollContent\)', '.contentMarginsCompat(.bottom, $1)'
    # contentMargins(.top, X, for: .scrollContent) -> contentMarginsCompat(.top, X)
    $c = $c -replace '\.contentMargins\(\.top, ([^,]+), for: \.scrollContent\)', '.contentMarginsCompat(.top, $1)'
    # contentMargins(.bottom, X) -> contentMarginsCompat(.bottom, X)
    $c = $c -replace '\.contentMargins\(\.bottom, ([^)]+)\)', '.contentMarginsCompat(.bottom, $1)'

    # scrollBounceBehavior(.basedOnSize) -> scrollBounceBasedOnSize()
    $c = $c -replace '\.scrollBounceBehavior\(\.basedOnSize\)', '.scrollBounceBasedOnSize()'

    # safeAreaPadding(proxy.safeAreaInsets) -> safeAreaPaddingCompat(proxy.safeAreaInsets)
    $c = $c -replace '\.safeAreaPadding\(proxy\.safeAreaInsets\)', '.safeAreaPaddingCompat(proxy.safeAreaInsets)'

    if ($c -ne $orig) {
        Set-Content $f.FullName $c -NoNewline
        Write-Host "Fixed: $($f.Name)"
    }
}
Write-Host 'API compat replacements done'
