$files = Get-ChildItem -Recurse -Filter '*.swift' -Path 'App' | Where-Object { $_.Name -notmatch 'Shim|Compat' }

foreach ($f in $files) {
    $c = Get-Content $f.FullName -Raw
    $orig = $c

    # .spring(duration: 0.25) -> .spring(response: 0.25, dampingFraction: 0.8)
    $c = $c -replace '\.spring\(duration: ([\d.]+)\)', '.spring(response: $1, dampingFraction: 0.8)'

    # .spring(duration: 0.3, ...) with extra params - handle common cases
    $c = $c -replace '\.spring\(duration: ([\d.]+), bounce: ([\d.]+)\)', '.spring(response: $1, dampingFraction: 0.75)'

    if ($c -ne $orig) {
        Set-Content $f.FullName $c -NoNewline
        Write-Host "Fixed spring: $($f.Name)"
    }
}
Write-Host 'spring fixes done'
