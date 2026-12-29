<#
.SYNOPSIS
  Builds build\Nearspan-Setup-<version>.exe: nearspan-core.exe and the app
  (staged in build\dist\Nearspan), packed into ProAnima Setup, the shared
  installer of the studio. Its code lives in proanima-brand\setup and is
  taken at the commit pinned in $setupCommit below; what it
  does for Nearspan is written in setup.toml next to this script.

  Uses $env:GO / $env:FLUTTER / $env:CARGO when set, else D:\Tools and
  the user's .cargo folder, else PATH.

.PARAMETER Brand
  The checkout of proanima-brand. By default the folder next to this
  repository.
#>
param(
    [string]$Brand = ''
)
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$dist = Join-Path $root 'build\dist\Nearspan'

function Find-Tool($envValue, $local, $name) {
    if ($envValue) { return $envValue }
    if (Test-Path $local) { return $local }
    return $name
}
$go = Find-Tool $env:GO 'D:\Tools\go\bin\go.exe' 'go'
$flutter = Find-Tool $env:FLUTTER 'D:\Tools\flutter\bin\flutter.bat' 'flutter'
$cargo = Find-Tool $env:CARGO (Join-Path $env:USERPROFILE '.cargo\bin\cargo.exe') 'cargo'

# ProAnima Setup is built from this commit of proanima-brand (rule inst-source: a pinned
# version), whatever the brand checkout has in its working tree or on its branch. A change
# to the installer is made in the brand first; then this commit moves.
# Brand 2.19.0: the window asks about usage statistics (statistics in setup.toml, required; the
# core takes the answer: core/service/setupchoice.go). Since 2.18.3 the installer asks for a
# restart of the computer when the old core does not end (restart_if_running and
# run_before_restart in setup.toml).
$setupCommit = '30f44c5defa591459f5d91e060d24bb0bc8ece63'

# Asked before the long builds, so a missing checkout fails at once.
if (-not $Brand) { $Brand = Join-Path (Split-Path $root -Parent) 'proanima-brand' }
if (-not (Test-Path (Join-Path $Brand '.git'))) {
    throw "No checkout of proanima-brand (ProAnima Setup) at $Brand. Check out https://github.com/ProAnima/proanima-brand next to this repository or pass -Brand <path>."
}
# git writes to stderr when the commit is missing; with 'Stop' that would end the script
# before the message below.
$ErrorActionPreference = 'Continue'
& git -C $Brand cat-file -e "${setupCommit}^{commit}" 2>&1 | Out-Null
$found = $LASTEXITCODE -eq 0
$ErrorActionPreference = 'Stop'
if (-not $found) {
    throw "proanima-brand at $Brand has no commit ${setupCommit}: run git -C `"$Brand`" fetch origin."
}
# setup\ of that commit, taken out into build\setup-src (git archive leaves the checkout alone).
$setupSrc = Join-Path $root 'build\setup-src'
if (Test-Path $setupSrc) { Remove-Item -Recurse -Force $setupSrc }
New-Item -ItemType Directory -Force -Path $setupSrc | Out-Null
$setupTar = Join-Path $root 'build\setup-src.tar'
& git -C $Brand archive --format=tar -o $setupTar $setupCommit setup
if ($LASTEXITCODE) { throw "git archive of proanima-brand $setupCommit failed" }
# Windows' own tar (bsdtar): a GNU tar from PATH would read "D:" as a remote host.
& (Join-Path $env:SystemRoot 'System32\tar.exe') -xf $setupTar -C $setupSrc
if ($LASTEXITCODE) { throw "unpacking ProAnima Setup failed" }
Remove-Item -Force $setupTar
$setupCrate = Join-Path $setupSrc 'setup\Cargo.toml'
Write-Host "ProAnima Setup from proanima-brand $($setupCommit.Substring(0, 8))"

# The version comes from the app: pubspec.yaml "version: 0.1.0+1".
$pubspec = Get-Content (Join-Path $root 'app\pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)') { throw 'no version in pubspec.yaml' }
$version = $Matches[1]
# The year of the copyright lines: the one the app shows in About.
$appInfo = Get-Content (Join-Path $root 'app\lib\core\app_info.dart') -Raw
if ($appInfo -notmatch 'appCopyrightYear = (\d{4});') { throw 'no appCopyrightYear in app_info.dart' }
$year = $Matches[1]

if (Test-Path $dist) { Remove-Item -Recurse -Force $dist }
New-Item -ItemType Directory -Force -Path $dist | Out-Null

# The program is free software (GPL-3.0-or-later): its licence travels with it.
Copy-Item -Path (Join-Path $root 'LICENSE') -Destination (Join-Path $dist 'LICENSE.txt')

Write-Host "Building nearspan-core.exe $version..."
$syso = Join-Path $root 'core\cmd\nearspan-core\rsrc_windows_amd64.syso'
Push-Location (Join-Path $root 'core')
try {
    $env:GOTOOLCHAIN = 'local'
    $env:CGO_ENABLED = '0'
    # What Windows shows in the properties of nearspan-core.exe: product,
    # version, publisher and copyright (ProAnima Brand: about-copyright).
    & $go run ./cmd/nearspan-winres -version $version -year $year -out $syso
    if ($LASTEXITCODE) { throw 'nearspan-winres failed' }
    # The licences of what the core is built from, for About in the app.
    & $go run ./cmd/nearspan-licenses -out (Join-Path $root 'app\assets\licenses\core.json')
    if ($LASTEXITCODE) { throw 'nearspan-licenses failed' }
    & $go build -trimpath -tags 'with_tailscale,with_utls,with_quic,with_gvisor' -ldflags "-s -w -X github.com/ProAnima/nearspan/core/version.Version=$version" `
        -o (Join-Path $dist 'nearspan-core.exe') ./cmd/nearspan-core
    if ($LASTEXITCODE) { throw 'go build failed' }
} finally {
    Pop-Location
    # Only this build's: a stale resource would label a later build.
    Remove-Item -Force -ErrorAction SilentlyContinue $syso
}

Write-Host 'Building the app...'
Push-Location (Join-Path $root 'app')
try {
    & $flutter build windows --release
    if ($LASTEXITCODE) { throw 'flutter build failed' }
} finally { Pop-Location }
Copy-Item -Path (Join-Path $root 'app\build\windows\x64\runner\Release\*') -Destination $dist -Recurse -Force

Write-Host 'Packing the installer...'
$setup = Join-Path $root "build\Nearspan-Setup-$version.exe"
if (Test-Path $setup) { Remove-Item -Force $setup }
# ProAnima Setup with this product built in: the manifest, the icon, the
# version and the year of the copyright line.
$target = Join-Path $root 'build\setup-target'
$env:PROANIMA_SETUP_MANIFEST = Join-Path $PSScriptRoot 'setup.toml'
$env:PROANIMA_SETUP_VERSION = $version
$env:PROANIMA_SETUP_YEAR = $year
& $cargo build --release --locked --manifest-path $setupCrate --target-dir $target
if ($LASTEXITCODE) { throw 'cargo build of ProAnima Setup failed' }
# The program asks for administrator rights when started as an installer;
# packing needs none. The pipe makes PowerShell wait for a program that
# has no console of its own.
$env:__COMPAT_LAYER = 'RunAsInvoker'
try {
    & (Join-Path $target 'release\proanima-setup.exe') --pack $setup $dist | Out-Host
    if ($LASTEXITCODE) { throw 'packing the installer failed' }
} finally {
    Remove-Item Env:__COMPAT_LAYER -ErrorAction SilentlyContinue
}
if (-not (Test-Path $setup)) { throw "the installer was not written: $setup" }
Write-Host "Installer: $setup" -ForegroundColor Green
