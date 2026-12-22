# Publishes an already-built Android APK: copies it into downloads/, updates
# builds.json and index.html, commits/pushes the site and announces it in the
# Lobby. Build the APK in Android Studio first (signed) - this script only ships it.
#
#   .\publish-android.ps1 -Apk ..\UpdatedV2\android\project\app\build\outputs\apk\release\app-release.apk `
#       -Version 1.1.2 -VersionCode 13 -Notes "Faster player|New episode picker"
param(
    [Parameter(Mandatory = $true)][string]$Apk,
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][int]$VersionCode,
    [string[]]$Notes = @(),
    [switch]$SkipSocial,
    [switch]$NoPush,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must look like 1.2.3 (got '$Version')" }
$apkPath = (Resolve-Path $Apk).Path
$apkName = "betterflix-$Version.apk"
$apkDest = Join-Path (Join-Path $root "downloads") $apkName
$sha = (Get-FileHash $apkPath -Algorithm SHA256).Hash
$sizeMb = [math]::Round((Get-Item $apkPath).Length / 1MB, 1)
$url = "https://cflixdev-projects.github.io/betterflix-site/downloads/$apkName"

if ($DryRun) {
    Write-Host "Dry run for Android $Version ($VersionCode)"
    Write-Host "  apk:     $apkPath"
    Write-Host "  dest:    downloads/$apkName ($sizeMb MB)"
    Write-Host "  sha256:  $sha"
    Write-Host "  url:     $url"
    Write-Host "  notes:   $($Notes.Count)"
    exit 0
}

$downloads = Join-Path $root "downloads"
if (-not (Test-Path $downloads)) { New-Item -ItemType Directory -Path $downloads | Out-Null }
Copy-Item $apkPath $apkDest -Force

# builds.json: deprecate the previous active Android build, add the new one.
$registryPath = Join-Path $root "builds.json"
$registry = Get-Content $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($build in $registry.builds) {
    if ($build.platform -eq "android" -and $build.status -eq "active") {
        $build.status = "deprecated"
        $build.message = "Neue Version verf" + [char]0x00FC + "gbar ($Version). Bitte aktualisieren."
    }
}
$newBuild = [ordered]@{
    id          = "android-$Version"
    platform    = "android"
    version     = $Version
    versionCode = $VersionCode
    file        = "downloads/$apkName"
    sha256      = $sha
    released    = (Get-Date -Format "yyyy-MM-dd")
    status      = "active"
    message     = ""
    # Shown in the in-app update dialog. Keep it short.
    changelog   = (($Notes | ForEach-Object { $_ -split ';' }) |
        Where-Object { $_.Trim() -ne '' } |
        ForEach-Object { $_.Trim() -replace '\|', ': ' }) -join "`n"
}
$registry.builds = @($newBuild) + @($registry.builds)
$registry.updated = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
[System.IO.File]::WriteAllText($registryPath, ($registry | ConvertTo-Json -Depth 12), $utf8NoBom)

# index.html: point the APK links at the new file and refresh the size text.
$indexPath = Join-Path $root "index.html"
$html = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
$html = [regex]::Replace($html, 'downloads/betterflix-\d+\.\d+\.\d+\.apk', "downloads/$apkName")
$html = [regex]::Replace($html, 'Android 8\+ · [\d.,]+&nbsp;MB', "Android 8+ · $sizeMb&nbsp;MB")
# The visible labels, not just the href: button text and the stats card.
$html = [regex]::Replace($html, '(Download APK · )\d+\.\d+\.\d+', "`${1}$Version")
$html = [regex]::Replace($html, '(<div class="stat"><strong>)\d+\.\d+\.\d+(</strong><span>android release)', "`${1}$Version`${2}")
[System.IO.File]::WriteAllText($indexPath, $html, $utf8NoBom)

Write-Host "Android $Version published locally ($apkName, $sizeMb MB)."
Write-Host "SHA-256: $sha"

if (-not $NoPush) {
    Push-Location $root
    try {
        git add -A
        git commit -m "Release Android $Version" | Out-Null
        git push
        Write-Host "Site pushed. GitHub Pages needs a minute."
    } finally {
        Pop-Location
    }
}

if (-not $SkipSocial) {
    $siteUrl = "https://cflixdev-projects.github.io/betterflix-site/"
    try {
        & (Join-Path $root "announce-social.ps1") `
            -Title "BetterFlix $Version f$([char]0x00FC)r Android ist da!" `
            -Notes $Notes `
            -Platform Android `
            -DownloadUrl $url
    } catch {
        Write-Host "WARN: Lobby announcement failed - the release itself is live." -ForegroundColor Yellow
    }
}
