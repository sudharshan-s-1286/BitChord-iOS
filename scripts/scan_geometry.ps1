# Replace onGeometryChange (iOS 17+) with GeometryReader background pattern
# Handles the common single-line form:
#   .onGeometryChange(for: T.self, of: { expr }) { value in body }
# and the two-arg form:
#   .onGeometryChange(for: T.self) { expr } action: { value in body }

$files = Get-ChildItem -Recurse -Filter '*.swift' -Path 'App'

foreach ($f in $files) {
    $content = Get-Content $f.FullName -Raw
    if (-not $content.Contains('onGeometryChange')) { continue }
    $original = $content

    # Pattern 1: .onGeometryChange(for: CGFloat.self, of: { expr }) { value in
    #   single-line body }
    # Replace with .background(GeometryReader { geo in Color.clear.onAppear { ... }.onChange(of: ...) { ... } })
    # We use a regex that captures the 'of' expression and the action body
    # This is complex multi-line; do file-by-file manual replacements below
    Write-Host "Has onGeometryChange: $($f.Name)"
}
Write-Host 'Scan complete - manual fixes needed for onGeometryChange files'
