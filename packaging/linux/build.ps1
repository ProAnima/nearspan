<#
.SYNOPSIS
  Builds build\linux\nearspan_<version>_amd64.deb and
  build\linux\nearspan-<version>-1.x86_64.rpm (x86_64), and the packages for
  servers, nearspan-server_<version>_<amd64|arm64>.deb and
  nearspan-server-<version>-1.<x86_64|aarch64>.rpm (docs\server.md).

  1. Builds nearspan-core for Linux here (pure Go, no cgo), once per package
     and format: the core updates itself with the package it came in
     (core/update, linux-x86_64-deb, linux-x86_64-rpm,
     linux-<x86_64|aarch64>-server-deb or -server-rpm in latest.json).
  2. Builds the image of server\Dockerfile (Ubuntu 22.04, rpmbuild) and runs
     server\build.sh in it: the server packages, the core alone.
  3. Builds the image of the Dockerfile next to this script (Ubuntu 22.04,
     Flutter, GTK) and runs build.sh in it: the app, then its packages.

  Needs Docker (Docker Desktop with Linux containers). Uses $env:GO when
  set, else D:\Tools\go\bin\go.exe, else PATH.

.PARAMETER ServerOnly
  Only the server packages: no Flutter, a minute instead of ten.
#>
param([switch]$ServerOnly)
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$out = Join-Path $root 'build\linux'
$image = 'nearspan-linux-build'

$go = if ($env:GO) { $env:GO } elseif (Test-Path 'D:\Tools\go\bin\go.exe') { 'D:\Tools\go\bin\go.exe' } else { 'go' }
& docker version --format '{{.Server.Version}}' | Out-Null
if ($LASTEXITCODE) { throw 'Docker is not running: start Docker Desktop.' }

# The version comes from the app: pubspec.yaml "version: 0.1.0+1".
$pubspec = Get-Content (Join-Path $root 'app\pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)') { throw 'no version+build in pubspec.yaml' }
$version = $Matches[1]
$build = $Matches[2]

$packages = @("nearspan-server_${version}_amd64.deb", "nearspan-server-$version-1.x86_64.rpm",
    "nearspan-server_${version}_arm64.deb", "nearspan-server-$version-1.aarch64.rpm")
# The cores to build: the package format, the architecture (Go's name), the
# folder in $out.
$cores = foreach ($arch in 'amd64', 'arm64') {
    foreach ($format in 'server-deb', 'server-rpm') { , @($format, $arch, "core-$format-$arch") }
}
if ($ServerOnly) {
    # The app's packages of an earlier build stay.
    foreach ($f in $packages) { Remove-Item -Force (Join-Path $out $f) -ErrorAction SilentlyContinue }
} else {
    $packages += "nearspan_${version}_amd64.deb", "nearspan-$version-1.x86_64.rpm"
    $cores += , @('deb', 'amd64', 'core-deb')
    $cores += , @('rpm', 'amd64', 'core-rpm')
    if (Test-Path $out) { Remove-Item -Recurse -Force $out }
}
New-Item -ItemType Directory -Force -Path $out | Out-Null

Push-Location (Join-Path $root 'core')
$saved = @{ GOOS = $env:GOOS; GOARCH = $env:GOARCH; CGO_ENABLED = $env:CGO_ENABLED; GOTOOLCHAIN = $env:GOTOOLCHAIN }
try {
    $env:GOTOOLCHAIN = 'local'
    # The licences of what the core is built from: for About in the app, and
    # as a text file for the server package.
    if (-not $ServerOnly) {
        & $go run ./cmd/nearspan-licenses -out (Join-Path $root 'app\assets\licenses\core.json')
        if ($LASTEXITCODE) { throw 'nearspan-licenses failed' }
    }
    & $go run ./cmd/nearspan-licenses -text (Join-Path $out 'THIRD-PARTY-LICENSES.txt')
    if ($LASTEXITCODE) { throw 'nearspan-licenses failed' }
    $env:GOOS = 'linux'
    $env:CGO_ENABLED = '0'
    foreach ($core in $cores) {
        $format, $env:GOARCH, $folder = $core
        Write-Host "Building nearspan-core $version for Linux ($format, $env:GOARCH)..."
        $ldflags = "-s -w -X github.com/ProAnima/nearspan/core/version.Version=$version" +
            " -X github.com/ProAnima/nearspan/core/update.packageFormat=$format"
        & $go build -trimpath -tags 'with_tailscale,with_utls,with_quic,with_gvisor' -ldflags $ldflags `
            -o (Join-Path $out "$folder\nearspan-core") ./cmd/nearspan-core
        if ($LASTEXITCODE) { throw "go build ($format) failed" }
    }
} finally {
    foreach ($k in $saved.Keys) {
        if ($saved[$k]) { Set-Item "Env:$k" $saved[$k] } else { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
    }
    Pop-Location
}

# Docker Desktop takes Windows paths with forward slashes.
$src = $root -replace '\\', '/'
$dst = $out -replace '\\', '/'

Write-Host 'Building the server packages in Docker...'
& docker build -t "$image-server" (Join-Path $PSScriptRoot 'server')
if ($LASTEXITCODE) { throw 'docker build (server) failed' }
& docker run --rm --network none -v "${src}:/src:ro" -v "${dst}:/out" -e "VERSION=$version" `
    "$image-server" sh /src/packaging/linux/server/build.sh
if ($LASTEXITCODE) { throw 'the build of the server packages failed' }

if (-not $ServerOnly) {
    Write-Host 'Building the Linux build image...'
    & docker build -t $image $PSScriptRoot
    if ($LASTEXITCODE) { throw 'docker build failed' }

    Write-Host 'Building the app and its packages in Docker...'
    # The pub cache stays in a volume between builds.
    & docker run --rm `
        -v "${src}:/src:ro" -v "${dst}:/out" -v 'nearspan-linux-pub:/root/.pub-cache' `
        -e "VERSION=$version" -e "BUILD=$build" `
        $image sh /src/packaging/linux/build.sh
    if ($LASTEXITCODE) { throw 'the Linux build failed' }
}

# What the packages were built from: release.ps1 -SkipBuild refuses a mix.
$commit = "$(& git -C $root rev-parse HEAD)"
if (& git -C $root status --porcelain -- core app packaging) { $commit += " with changes of $(Get-Date -Format s)" }
$groups = if ($ServerOnly) { , 'server' } else { 'server', 'desktop' }
foreach ($g in $groups) { [IO.File]::WriteAllText((Join-Path $out "built-from-$g.txt"), $commit) }

foreach ($f in $packages) {
    if (-not (Test-Path (Join-Path $out $f))) { throw "missing $f" }
    Write-Host "Package: $(Join-Path $out $f)" -ForegroundColor Green
}
