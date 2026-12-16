<#
.SYNOPSIS
  Builds the Android app: nearspan-core as an AAR (gomobile), then the APK
  (Flutter) into build\Nearspan-<version>.apk.

  Needs Go, gomobile (go install golang.org/x/mobile/cmd/gomobile@latest),
  Flutter, the Android SDK and NDK. Uses $env:GO / $env:FLUTTER /
  $env:ANDROID_HOME / $env:ANDROID_NDK_HOME when set, else D:\Tools and
  D:\Android\Sdk.
#>
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
function Find-Tool($envValue, $local, $name) {
    if ($envValue) { return $envValue }
    if (Test-Path $local) { return $local }
    return $name
}
$goBin = Split-Path (Find-Tool $env:GO 'D:\Tools\go\bin\go.exe' 'go')
$flutter = Find-Tool $env:FLUTTER 'D:\Tools\flutter\bin\flutter.bat' 'flutter'
$gomobile = Find-Tool $null (Join-Path $env:USERPROFILE 'go\bin\gomobile.exe') 'gomobile'
if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = 'D:\Android\Sdk' }
if (-not $env:ANDROID_NDK_HOME) {
    $env:ANDROID_NDK_HOME = (Get-ChildItem (Join-Path $env:ANDROID_HOME 'ndk') | Sort-Object Name | Select-Object -Last 1).FullName
}
if ($goBin) { $env:PATH = "$goBin;$(Join-Path $env:USERPROFILE 'go\bin');$env:PATH" }
$env:GOTOOLCHAIN = 'local'

# The JDK on Windows fails with "Unable to establish loopback connection"
# when its temp or Gradle's home is under a non-ASCII user folder: keep
# both on an ASCII path. $env:NEARSPAN_BUILD_TMP names one that several
# checkouts can share (Gradle's cache is large); by default it is
# build\android-scratch of this checkout, which git ignores.
$scratch = if ($env:NEARSPAN_BUILD_TMP) { $env:NEARSPAN_BUILD_TMP } else { Join-Path $root 'build\android-scratch' }
if ($scratch -match '[^\x00-\x7F]') {
    throw "The build folder $scratch is not an ASCII path: set NEARSPAN_BUILD_TMP to one, such as D:\nearspan-build."
}
New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'tmp'), (Join-Path $scratch 'gradle-home') | Out-Null
$env:TEMP = $env:TMP = Join-Path $scratch 'tmp'
$env:GRADLE_USER_HOME = Join-Path $scratch 'gradle-home'

# Windows PowerShell turns every stderr line of a native tool into an error
# (the JDK always prints "Picked up JAVA_TOOL_OPTIONS" there): judge the tools
# by their exit codes only.
$ErrorActionPreference = 'Continue'
$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$env:TEMP -Djava.io.tmpdir=$env:TEMP"

$pubspec = Get-Content (Join-Path $root 'app\pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)') { throw 'no version in pubspec.yaml' }
$version = $Matches[1]

# The release key: %USERPROFILE%\.proanima\nearspan-release.jks and its
# .properties ($env:PROANIMA_SIGNING_DIR elsewhere). Without it the APK is
# signed with the debug key and cannot update an installed release.
$signing = if ($env:PROANIMA_SIGNING_DIR) { $env:PROANIMA_SIGNING_DIR } else { Join-Path $env:USERPROFILE '.proanima' }
$props = Join-Path $signing 'nearspan-release.properties'
if (-not (Test-Path $props)) {
    Write-Warning "No release key in ${signing}: the APK is signed with the debug key."
}
# Gradle reads a copy of the key on the ASCII scratch path (the JDK cannot
# open the non-ASCII user folder), which lives only while the APK is built.
# A copy left by a build that was killed is removed here.
$keyDir = Join-Path $scratch 'signing'
Remove-Item (Join-Path $scratch 'nearspan-release.jks'), $keyDir -Recurse -Force -ErrorAction SilentlyContinue

Write-Host 'Building nearspan-core.aar (arm64, armv7)...'
$libs = Join-Path $root 'app\android\app\libs'
New-Item -ItemType Directory -Force -Path $libs | Out-Null
Push-Location (Join-Path $root 'core')
try {
    $argv = @('bind', '-target=android/arm64,android/arm', '-androidapi', '24', '-javapkg', 'net.proanima.nearspan.core',
        '-tags', 'with_tailscale,with_utls,with_quic,with_gvisor', '-ldflags', "-s -w -X github.com/ProAnima/nearspan/core/version.Version=$version", '-trimpath',
        '-o', (Join-Path $libs 'nearspan-core.aar'), './mobile')
    # The licences of what the core is built from, for About in the app.
    & go run ./cmd/nearspan-licenses -out (Join-Path $root 'app\assets\licenses\core.json')
    if ($LASTEXITCODE) { throw 'nearspan-licenses failed' }
    & $gomobile @argv
    if ($LASTEXITCODE) { throw 'gomobile bind failed' }
} finally { Pop-Location }

Write-Host 'Building the APK...'
Push-Location (Join-Path $root 'app')
try {
    if (Test-Path $props) {
        $p = @{}
        foreach ($line in Get-Content $props) { if ($line -match '^\s*([^=#]+)=(.*)$') { $p[$Matches[1].Trim()] = $Matches[2] } }
        New-Item -ItemType Directory -Force -Path $keyDir | Out-Null
        $env:NEARSPAN_KEYSTORE = Join-Path $keyDir 'nearspan-release.jks'
        Copy-Item (Join-Path $signing 'nearspan-release.jks') $env:NEARSPAN_KEYSTORE -Force
        $env:NEARSPAN_KEYSTORE_PASSWORD = $p['storePassword']
        $env:NEARSPAN_KEY_ALIAS = $p['keyAlias']
        $env:NEARSPAN_KEY_PASSWORD = $p['keyPassword']
        $p = $null
    }
    & $flutter build apk --release --target-platform android-arm64,android-arm
    if ($LASTEXITCODE) { throw 'flutter build apk failed' }
} finally {
    Pop-Location
    Remove-Item $keyDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item Env:NEARSPAN_KEYSTORE, Env:NEARSPAN_KEYSTORE_PASSWORD, Env:NEARSPAN_KEY_ALIAS, Env:NEARSPAN_KEY_PASSWORD -ErrorAction SilentlyContinue
}

$apk = Join-Path $root "build\Nearspan-$version.apk"
New-Item -ItemType Directory -Force -Path (Split-Path $apk) | Out-Null
Copy-Item (Join-Path $root 'app\build\app\outputs\flutter-apk\app-release.apk') $apk -Force
Write-Host "APK: $apk" -ForegroundColor Green
