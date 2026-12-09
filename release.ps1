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
# Fixed-width code, matching the EXE build: 1.1.25 -> 1012500, 1.2.0 -> 1020000.
# The old "strip the dots" trick made 1.2.0 smaller than 1.1.25.
$versionParts = $Version -split '\.'
$versionCode = [int]$versionParts[0] * 1000000 + [int]$versionParts[1] * 10000 + [int]$versionParts[2] * 100

# versionWin.json: this is what the EXE updater reads, including the popup text.
$manifest = [ordered]@{
    version      = $Version
    download_url = $url
    sha256       = $sha.ToLower()
    changelog    = $Changelog
}
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$manifestJson = $manifest | ConvertTo-Json
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "versionWin.json"), $manifestJson, $utf8NoBom)

# builds.json: registry for the admin panel and the blocking/deprecation logic.
# Read it as UTF-8 explicitly: Windows PowerShell 5.1 defaults to the ANSI
# codepage and would turn "ü" into mojibake, which then piled up on every run.
$registry = Get-Content builds.json -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($build in $registry.builds) {
    if ($build.platform -eq "windows" -and $build.status -eq "active") {
        $build.status = "deprecated"
        $build.message = "Neue Version verf" + [char]0x00FC + "gbar ($Version). Bitte aktualisieren."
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
$registryJson = $registry | ConvertTo-Json -Depth 12
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "builds.json"), $registryJson, $utf8NoBom)

Write-Host "Updated versionWin.json and builds.json for $Version ($versionCode)."
Write-Host "Installer: $fileName"
Write-Host "SHA-256:   $sha"
Write-Host "Next: git add -A; git commit -m 'Release $Version'; git push"
