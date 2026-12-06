# Fix all iOS 17-only onChange(of:) patterns across all App Swift files
# iOS 16 onChange uses single-parameter closure: { newValue in }
# iOS 17 added: two-parameter { _, newValue in }, initial: parameter, and no-param { }

$files = Get-ChildItem -Recurse -Filter '*.swift' -Path 'App'

foreach ($f in $files) {
    $content = Get-Content $f.FullName -Raw
    $original = $content

    # Pattern: .onChange(of: X) { _, Y in  ->  .onChange(of: X) { Y in
    $content = $content -replace '\.onChange\(of: ([^)]+)\) \{ _, (\w+) in', '.onChange(of: $1) { $2 in'

    # Pattern: .onChange(of: X) { _, _ in  ->  .onChange(of: X) { _ in
    $content = $content -replace '\.onChange\(of: ([^)]+)\) \{ _, _ in', '.onChange(of: $1) { _ in'

    # Pattern: .onChange(of: X, initial: true) { Y in  ->  .onAppear { } + .onChange(of: X) { Y in
    # (simple no-body version - just strip initial:true)
    $content = $content -replace '\.onChange\(of: ([^,]+), initial: true\) \{ (\w+) in', '.onChange(of: $1) { $2 in'

    # Pattern: .onChange(of: X, initial: true) { _ in  ->  .onChange(of: X) { _ in
    $content = $content -replace '\.onChange\(of: ([^,]+), initial: true\) \{ _ in', '.onChange(of: $1) { _ in'

    # Pattern: .onChange(of: X, initial: true) {  (no param, trailing closure)
    $content = $content -replace '\.onChange\(of: ([^,]+), initial: true\) \{', '.onChange(of: $1) {'

    # Pattern: .onChange(of: X) { (no param at all, single-line action)
    # e.g. .onChange(of: runnable, initial: true) { clock.isRunnable = runnable }
    # already handled above

    if ($content -ne $original) {
        Set-Content $f.FullName $content -NoNewline
        Write-Host "Fixed: $($f.Name)"
    }
}

Write-Host 'onChange fixes complete'
