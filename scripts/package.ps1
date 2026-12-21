$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $root 'out'
New-Item -Type Directory -Force $out | Out-Null
Push-Location (Join-Path $root 'apps/mobile')
try {
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE) { throw 'Dependency lock mismatch' }
    flutter analyze
    if ($LASTEXITCODE) { throw 'Analysis failed' }
    flutter test
    if ($LASTEXITCODE) { throw 'Tests failed' }
    flutter build apk --debug --no-pub
    if ($LASTEXITCODE) { throw 'APK build failed' }
    $version = (Select-String -LiteralPath 'pubspec.yaml' -Pattern '^version:\s+(\d+\.\d+\.\d+\+\d+)$').Matches[0].Groups[1].Value.Replace('+','-')
    $name = "dayleaf-$version-debug.apk"
    $dest = Join-Path $out $name
    Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-debug.apk' -Destination $dest
    "$((Get-FileHash $dest).Hash.ToLower())  $name" | Set-Content (Join-Path $out 'SHA256SUMS')
} finally { Pop-Location }
git -C $root archive --format=zip --output="$out/dayleaf-source.zip" HEAD
