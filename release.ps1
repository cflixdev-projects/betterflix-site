# One-command release note helper for the BetterFlix site.
#
#   .\release.ps1 -Version 1.1.6 -Changelog "Blur backdrop, glass UI, Poppins" `
#                 -Installer .\downloads\BetterFlix-Setup-1.1.6.exe
#
# It updates versionWin.json (version, URL, SHA-256, changelog that the in-app
# update popup shows) and adds the build to builds.json as the active Windows
# build, deprecating the previous one. Commit and push afterwards.
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$Changelog,
    [Parameter(Mandatory = $true)][string]$Installer,
    [string]$Status = "active"
)

$ErrorActionPreference = "Stop"
$installerPath = (Resolve-Path $Installer).Path
$fileName = Split-Path $installerPath -Leaf
$sha = (Get-FileHash $installerPath -Algorithm SHA256).Hash
$url = "https://cflixdev-projects.github.io/betterflix-site/downloads/$fileName"
$versionCode = [int](($Version -replace '\.', '') + '00')

# versionWin.json: this is what the EXE updater reads, including the popup text.
$manifest = [ordered]@{
    version      = $Version
    download_url = $url
    sha256       = $sha.ToLower()
    changelog    = $Changelog
}
$manifest | ConvertTo-Json | Set-Content versionWin.json -Encoding utf8

# builds.json: registry for the admin panel and the blocking/deprecation logic.
$registry = Get-Content builds.json -Raw | ConvertFrom-Json
foreach ($build in $registry.builds) {
    if ($build.platform -eq "windows" -and $build.status -eq "active") {
        $build.status = "deprecated"
        $build.message = "Neue Version verf\u00fcgbar ($Version). Bitte aktualisieren."
    }
}
$newBuild = [ordered]@{
    id          = "windows-$Version"
    platform    = "windows"
    version     = $Version
    versionCode = $versionCode
    file        = "downloads/$fileName"
    sha256      = $sha
    released    = (Get-Date -Format "yyyy-MM-dd")
    status      = $Status
    message     = ""
}
$registry.builds = @($newBuild) + @($registry.builds)
$registry.updated = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$registry | ConvertTo-Json -Depth 12 | Set-Content builds.json -Encoding utf8

Write-Host "Updated versionWin.json and builds.json for $Version ($versionCode)."
Write-Host "Installer: $fileName"
Write-Host "SHA-256:   $sha"
Write-Host "Next: git add -A; git commit -m 'Release $Version'; git push"
