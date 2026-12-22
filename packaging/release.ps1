<#
.SYNOPSIS
  Builds, signs and drafts a Nearspan release for auto-update.

  1. The version comes from app\pubspec.yaml; CHANGELOG.md must have a
     "## [X.Y.Z]" section: it becomes the release notes.
  2. Builds the Windows installer, the APK and the Linux packages
     (packaging\windows\build.ps1, packaging\android\build.ps1 with the
     release key, packaging\linux\build.ps1 in Docker).
  3. Signs them all with the update key (%USERPROFILE%\.proanima\nearspan-update.key,
     or $env:PROANIMA_SIGNING_DIR) and checks the signatures against the key
     built into the core.
  4. Writes latest.json and SHA256SUMS and creates a draft GitHub release
     vX.Y.Z with the installer, the APK, the .deb and the .rpm of the app
     and of the server package, latest.json and SHA256SUMS (as the ProAnima
     account); the notes repeat the sums.

  Then: publish the draft on GitHub, and promote the version to stable (or
  beta) in ProAnima Hub (https://hub.proanima.net). Installed copies pick it
  up within six hours, or at once with "Check now".

.PARAMETER Prerelease
  Marks the GitHub release as a pre-release.
.PARAMETER SkipBuild
  Signs and drafts the files already in build\ (after a separate build).
#>
param([switch]$Prerelease, [switch]$SkipBuild)
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$repo = 'ProAnima/nearspan'
$pubspec = Get-Content (Join-Path $root 'app\pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)') { throw 'no version+build in pubspec.yaml' }
$version = $Matches[1]
$build = $Matches[2]
$tag = "v$version"

# About shows the version written in app_info.dart: it must be the same.
$appInfo = Get-Content (Join-Path $root 'app\lib\core\app_info.dart') -Raw
if ($appInfo -notmatch "(?m)^const appVersion = '$([regex]::Escape($version))';" -or $appInfo -notmatch "(?m)^const appBuild = $build;") {
    throw "app\lib\core\app_info.dart does not say $version+$build like pubspec.yaml"
}

# Both keys before anything is built: an APK signed with the debug key would
# install as a first release and then refuse every later update.
$signing = if ($env:PROANIMA_SIGNING_DIR) { $env:PROANIMA_SIGNING_DIR } else { Join-Path $env:USERPROFILE '.proanima' }
foreach ($name in 'nearspan-update.key', 'nearspan-release.jks', 'nearspan-release.properties') {
    if (-not (Test-Path (Join-Path $signing $name))) { throw "no $name in $signing" }
}

# Release notes: the version's section of CHANGELOG.md.
$changelog = Get-Content (Join-Path $root 'CHANGELOG.md') -Raw -Encoding UTF8
$pattern = '(?ms)^## \[' + [regex]::Escape($version) + '\][^\n]*\n(.*?)(?=^## \[|\z)'
if ($changelog -notmatch $pattern) { throw "CHANGELOG.md has no '## [$version]' section" }
$notes = $Matches[1].Trim()
$out = Join-Path $root 'build'
$notesFile = Join-Path $out "notes-$version.md"
New-Item -ItemType Directory -Force -Path $out | Out-Null
[IO.File]::WriteAllText($notesFile, $notes + "`n", (New-Object Text.UTF8Encoding $false))

if (-not $SkipBuild) {
    & (Join-Path $PSScriptRoot 'windows\build.ps1')
    if (-not $?) { throw 'the Windows build failed' }
    & (Join-Path $PSScriptRoot 'android\build.ps1')
    if (-not $?) { throw 'the Android build failed' }
    & (Join-Path $PSScriptRoot 'linux\build.ps1')
    if (-not $?) { throw 'the Linux build failed' }
}
$setup = Join-Path $out "Nearspan-Setup-$version.exe"
$apk = Join-Path $out "Nearspan-$version.apk"
$deb = Join-Path $out "linux\nearspan_${version}_amd64.deb"
$rpm = Join-Path $out "linux\nearspan-$version-1.x86_64.rpm"
$serverDeb = Join-Path $out "linux\nearspan-server_${version}_amd64.deb"
$serverRpm = Join-Path $out "linux\nearspan-server-$version-1.x86_64.rpm"
$serverDebArm = Join-Path $out "linux\nearspan-server_${version}_arm64.deb"
$serverRpmArm = Join-Path $out "linux\nearspan-server-$version-1.aarch64.rpm"
$files = @($setup, $apk, $deb, $rpm, $serverDeb, $serverRpm, $serverDebArm, $serverRpmArm)
foreach ($f in $files) { if (-not (Test-Path $f)) { throw "missing $f" } }
# linux\build.ps1 -ServerOnly leaves the app's packages of an earlier build.
$from = foreach ($g in 'server', 'desktop') {
    $note = Join-Path $out "linux\built-from-$g.txt"
    if (Test-Path $note) { [IO.File]::ReadAllText($note) } else { "unknown ($g)" }
}
if ($from[0] -ne $from[1]) {
    throw "the Linux packages are of different builds ($($from -join ' and ')): run packaging\linux\build.ps1 without -ServerOnly"
}

# The release tool (signing, verifying against the core's key, latest.json).
$go = if ($env:GO) { $env:GO } elseif (Test-Path 'D:\Tools\go\bin\go.exe') { 'D:\Tools\go\bin\go.exe' } else { 'go' }
$tool = Join-Path $out 'nearspan-release.exe'
Push-Location (Join-Path $root 'core')
try {
    & $go build -trimpath -o $tool ./cmd/nearspan-release
    if ($LASTEXITCODE) { throw 'building nearspan-release failed' }
} finally { Pop-Location }

$key = Join-Path $signing 'nearspan-update.key'
if (-not (Test-Path $key)) { throw "no update key at $key" }
& $tool sign -key $key -version $version @files
if ($LASTEXITCODE) { throw 'signing failed' }
& $tool verify @files
if ($LASTEXITCODE) { throw 'the signatures do not match the key built into the core' }

$base = "https://github.com/$repo/releases/download/$tag"
$setupName = Split-Path $setup -Leaf
$apkName = Split-Path $apk -Leaf
$debName = Split-Path $deb -Leaf
$rpmName = Split-Path $rpm -Leaf
$serverDebName = Split-Path $serverDeb -Leaf
$serverRpmName = Split-Path $serverRpm -Leaf
$serverDebArmName = Split-Path $serverDebArm -Leaf
$serverRpmArmName = Split-Path $serverRpmArm -Leaf
$latest = Join-Path $out 'latest.json'
& $tool manifest -version $version -notes $notesFile -out $latest `
    "windows-x86_64=$base/$setupName=$setup" `
    "android-nearspan-aarch64=$base/$apkName=$apk" `
    "android-nearspan-armv7=$base/$apkName=$apk" `
    "linux-x86_64-deb=$base/$debName=$deb" `
    "linux-x86_64-rpm=$base/$rpmName=$rpm" `
    "linux-x86_64-server-deb=$base/$serverDebName=$serverDeb" `
    "linux-x86_64-server-rpm=$base/$serverRpmName=$serverRpm" `
    "linux-aarch64-server-deb=$base/$serverDebArmName=$serverDebArm" `
    "linux-aarch64-server-rpm=$base/$serverRpmArmName=$serverRpmArm"
if ($LASTEXITCODE) { throw 'writing latest.json failed' }

# SHA256SUMS beside the files (sec-upd-codesign: checksums next to the release),
# in the format sha256sum -c reads: every file of the release and latest.json.
$hashes = foreach ($f in $files + @($latest)) { "$((Get-FileHash $f -Algorithm SHA256).Hash.ToLower())  $(Split-Path $f -Leaf)" }
$sums = Join-Path $out 'SHA256SUMS'
[IO.File]::WriteAllText($sums, ($hashes -join "`n") + "`n", (New-Object Text.UTF8Encoding $false))
$assets = $files + @($latest, $sums)

# The draft release, as the ProAnima account.
$env:GH_TOKEN = (& gh auth token --user ProAnima)
if (-not $env:GH_TOKEN) { throw 'gh has no ProAnima account: gh auth login' }
try {
    $fence = '```'
    $body = $notes + "`n`nSHA-256:`n$fence`n" + ($hashes -join "`n") + "`n$fence`n"
    $bodyFile = Join-Path $out "release-body-$version.md"
    [IO.File]::WriteAllText($bodyFile, $body, (New-Object Text.UTF8Encoding $false))
    $argv = @('release', 'create', $tag, '--repo', $repo, '--target', 'main', '--draft',
        '--title', "Nearspan $version", '--notes-file', $bodyFile) + $assets
    if ($Prerelease) { $argv += '--prerelease' }
    # gh writes to stderr when GitHub drops the connection; with 'Stop' that
    # ended the script before the retries below could run.
    $ErrorActionPreference = 'Continue'
    $done = $false
    for ($i = 1; $i -le 3 -and -not $done; $i++) {
        & gh @argv
        if ($LASTEXITCODE -eq 0) { $done = $true } else {
            Write-Warning "gh failed (attempt $i); retrying"
            Start-Sleep 5
            # A half-made draft: upload what is missing on the next try.
            & gh release view $tag --repo $repo *> $null
            if ($LASTEXITCODE -eq 0) {
                & gh release upload $tag --repo $repo --clobber @assets
                if ($LASTEXITCODE -eq 0) { $done = $true }
            }
        }
    }
    if (-not $done) { throw 'creating the draft release failed' }
} finally { Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue }

Write-Host ''
Write-Host "Draft release $tag is ready: https://github.com/$repo/releases" -ForegroundColor Green
Write-Host 'Next: publish it, then promote it in ProAnima Hub (https://hub.proanima.net).'
