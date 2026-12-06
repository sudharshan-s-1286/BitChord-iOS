$p = 'App\BitChord.xcodeproj\project.pbxproj'
$c = Get-Content $p -Raw

# Add Perception build file entry (PBXBuildFile)
$perceptionBuildFile = "`t`tBC000000000000000000001E /* Perception in Frameworks */ = {isa = PBXBuildFile; productRef = BC000000000000000000001C /* Perception */; };"
$c = $c -replace '(BC000000000000000000000E /\* BitChordKit in Frameworks \*/ = \{isa = PBXBuildFile; productRef = BC000000000000000000000C /\* BitChordKit \*/; \};)', "`$1`r`n$perceptionBuildFile"

# Add Perception to Frameworks build phase
$c = $c -replace '(BC000000000000000000000E /\* BitChordKit in Frameworks \*/,)', "`$1`r`n`t`t`t`t`tBC000000000000000000001E /* Perception in Frameworks */,"

# Add Perception product dependency to target
$c = $c -replace '(BC000000000000000000000C /\* BitChordKit \*/,)', "`$1`r`n`t`t`t`t`tBC000000000000000000001C /* Perception */,"

# Add XCSwiftPackageProductDependency for Perception
$perceptionDep = "`t`tBC000000000000000000001C /* Perception */ = {`r`n`t`t`tisa = XCSwiftPackageProductDependency;`r`n`t`t`tpackage = BC000000000000000000000B /* XCLocalSwiftPackageReference `"../BitChordKit`" */;`r`n`t`t`tproductName = Perception;`r`n`t`t};"
$c = $c -replace '(/\* End XCSwiftPackageProductDependency section \*/)', "$perceptionDep`r`n`$1"

Set-Content $p $c -NoNewline
Write-Host 'Added Perception to Xcode project'
