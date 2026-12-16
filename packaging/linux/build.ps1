<#
.SYNOPSIS
  Builds build\linux\nearspan_<version>_amd64.deb and
  build\linux\nearspan-<version>-1.x86_64.rpm (x86_64).

  1. Builds nearspan-core for Linux here (pure Go, no cgo), once per package
     format: the core updates itself with the format it came in
     (core/update, linux-x86_64-deb or linux-x86_64-rpm in latest.json).
  2. Builds the image of the Dockerfile next to this script (Ubuntu 22.04,
     Flutter, GTK) and runs build.sh in it: the app, then both packages.

  Needs Docker (Docker Desktop with Linux containers). Uses $env:GO when
  set, else D:\Tools\go\bin\go.exe, else PATH.
#>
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

if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force -Path $out | Out-Null

Push-Location (Join-Path $root 'core')
$saved = @{ GOOS = $env:GOOS; GOARCH = $env:GOARCH; CGO_ENABLED = $env:CGO_ENABLED; GOTOOLCHAIN = $env:GOTOOLCHAIN }
try {
    $env:GOTOOLCHAIN = 'local'
    # The licences of what the core is built from, for About in the app.
    & $go run ./cmd/nearspan-licenses -out (Join-Path $root 'app\assets\licenses\core.json')
    if ($LASTEXITCODE) { throw 'nearspan-licenses failed' }
    $env:GOOS = 'linux'
    $env:GOARCH = 'amd64'
    $env:CGO_ENABLED = '0'
    foreach ($format in 'deb', 'rpm') {
        Write-Host "Building nearspan-core $version for Linux ($format)..."
        $ldflags = "-s -w -X github.com/ProAnima/nearspan/core/version.Version=$version" +
            " -X github.com/ProAnima/nearspan/core/update.packageFormat=$format"
        & $go build -trimpath -tags 'with_tailscale,with_utls,with_quic,with_gvisor' -ldflags $ldflags `
            -o (Join-Path $out "core-$format\nearspan-core") ./cmd/nearspan-core
        if ($LASTEXITCODE) { throw "go build ($format) failed" }
    }
} finally {
    foreach ($k in $saved.Keys) {
        if ($saved[$k]) { Set-Item "Env:$k" $saved[$k] } else { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
    }
    Pop-Location
}

Write-Host 'Building the Linux build image...'
& docker build -t $image $PSScriptRoot
if ($LASTEXITCODE) { throw 'docker build failed' }

Write-Host 'Building the app and the packages in Docker...'
# Docker Desktop takes Windows paths with forward slashes. The pub cache
# stays in a volume between builds.
$src = $root -replace '\\', '/'
$dst = $out -replace '\\', '/'
& docker run --rm `
    -v "${src}:/src:ro" -v "${dst}:/out" -v 'nearspan-linux-pub:/root/.pub-cache' `
    -e "VERSION=$version" -e "BUILD=$build" `
    $image sh /src/packaging/linux/build.sh
if ($LASTEXITCODE) { throw 'the Linux build failed' }

foreach ($f in "nearspan_${version}_amd64.deb", "nearspan-$version-1.x86_64.rpm") {
    if (-not (Test-Path (Join-Path $out $f))) { throw "missing $f" }
    Write-Host "Package: $(Join-Path $out $f)" -ForegroundColor Green
}
