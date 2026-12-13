# One-command publish for the BetterFlix site.
#
#   .\publish.ps1 -Version 1.1.26 `
#                 -Notes "Glass fixes|Every dialog is fully frosted now","New row arrows|Hover radius +2 px" `
#                 -Installer C:\path\dist\BetterFlix-Setup-1.1.26.exe `
#                 -Portable  C:\path\dist\BetterFlix-v1.1.26-WIN.rar
#
# It reads the previous version and SHA-256 straight from index.html (no
# constants to edit), copies the artifacts into downloads/, rebuilds the
# update-log block, updates every version/SHA/link on the page, refreshes
# versionWin.json + builds.json through release.ps1, then commits and pushes.
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string[]]$Notes,
    [Parameter(Mandatory = $true)][string]$Installer,
    [string]$Portable = "",
    [string]$Summary = "",
    [switch]$NoPush,
    [switch]$SkipSocial,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Fail([string]$message) {
    Write-Host "ERROR: $message" -ForegroundColor Red
    exit 1
}

function HtmlEnc([string]$value) {
    return $value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
}

if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    Fail "Version must look like 1.2.3 (got '$Version')"
}

$installerPath = (Resolve-Path $Installer).Path
$installerName = Split-Path $installerPath -Leaf
if ($installerName -ne "BetterFlix-Setup-$Version.exe") {
    Fail "Installer '$installerName' does not match BetterFlix-Setup-$Version.exe"
}

$indexPath = Join-Path $root "index.html"
$html = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)

# --- previous version + SHA straight from the page ---------------------------
$versionMatch = [regex]::Match($html, '"softwareVersion":\s*"([0-9]+\.[0-9]+\.[0-9]+)"')
if (-not $versionMatch.Success) { Fail "Could not read the current version from index.html" }
$oldVersion = $versionMatch.Groups[1].Value

$shaMatch = [regex]::Match($html, '<code class="sha-value">([0-9A-Fa-f]{64})</code>')
if (-not $shaMatch.Success) { Fail "Could not read the current SHA-256 from index.html" }
$oldSha = $shaMatch.Groups[1].Value.ToUpperInvariant()

if ($oldVersion -eq $Version) {
    # A previous run may have prepared this release and only failed at push.
    # If index.html, the manifest and the installer all match, finish the push
    # (or report success) instead of failing the whole release.
    $manifestVersion = ""
    $manifestPath = Join-Path $root "versionWin.json"
    if (Test-Path $manifestPath) {
        try {
            $manifestVersion = (Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json).version
        } catch { }
    }
    $preparedInstaller = Join-Path $root "downloads\BetterFlix-Setup-$Version.exe"
    $prepared = $false
    if ($manifestVersion -eq $Version -and (Test-Path $preparedInstaller)) {
        $preparedSha = (Get-FileHash $preparedInstaller -Algorithm SHA256).Hash
        $prepared = ($preparedSha -eq $oldSha)
    }
    if ($prepared) {
        Write-Host "Release $Version is already prepared - checking the push."
        if ($NoPush) {
            Write-Host "NoPush set - nothing to do."
            exit 0
        }
        Push-Location $root
        try {
            git push
            if ($LASTEXITCODE -ne 0) { Fail "git push failed" }
        } finally {
            Pop-Location
        }
        Write-Host "Site is up to date."
        exit 0
    }
    Fail "index.html already says $Version, but the manifest or installer does not match - fix the site repo first"
}

$newSha = (Get-FileHash $installerPath -Algorithm SHA256).Hash

# --- notes: "Title|Description" entries, ; or newline separated --------------
$items = @()
foreach ($rawNote in $Notes) {
    foreach ($part in ($rawNote -split ';')) {
        $entry = $part.Trim()
        if ($entry -eq "") { continue }
        $separator = $entry.IndexOf('|')
        if ($separator -lt 1 -or $separator -ge ($entry.Length - 1)) {
            Fail "Note '$entry' must look like 'Title|Description'"
        }
        $items += [pscustomobject]@{
            Title = $entry.Substring(0, $separator).Trim()
            Text  = $entry.Substring($separator + 1).Trim()
        }
    }
}
if ($items.Count -eq 0) { Fail "At least one -Notes entry is required" }

if ($Summary -eq "") {
    $Summary = ($items | ForEach-Object { $_.Text }) -join " "
}

# --- rebuild the update-log block -------------------------------------------
$date = (Get-Date).ToString("d MMM yyyy", [System.Globalization.CultureInfo]::InvariantCulture)
$lines = @()
$lines += '    <div class="ul-head">'
$lines += '      <div>'
$lines += '        <span class="eyebrow">Update log</span>'
$lines += "        <h2 class=""ul-title"">What changed in $Version</h2>"
$lines += '      </div>'
$lines += '      <a class="ul-version" href="#download">'
$lines += "        <span class=""ul-v"">$Version</span>"
$lines += "        <span class=""ul-date"">Windows &middot; $date</span>"
$lines += '      </a>'
$lines += '    </div>'
$lines += '    <ol class="ul-list">'
$number = 0
foreach ($item in $items) {
    $number++
    $num = $number.ToString("00")
    $lines += "      <li><span class=""ul-n"">$num</span><strong>$(HtmlEnc $item.Title)</strong><span>$(HtmlEnc $item.Text)</span></li>"
}
$lines += '    </ol>'
$block = ($lines -join "`n")

$logPattern = '(?s)(<!-- RELEASE-LOG:START -->)(.*?)(<!-- RELEASE-LOG:END -->)'
if (-not [regex]::IsMatch($html, $logPattern)) {
    Fail "RELEASE-LOG markers are missing in index.html"
}
$token = "__BF_RELEASE_LOG_BLOCK__"
$html = [regex]::Replace($html, $logPattern, "`$1`n$token`n    `$3")
$html = $html.Replace($token, $block)

# --- version, SHA and every download link -----------------------------------
# Only skip real neighbours (11.1.25 or 1.1.250). A following dot is fine and
# must match, otherwise links to "...-1.1.25.exe" would never be updated.
$versionPattern = '(?<!\d)' + [regex]::Escape($oldVersion) + '(?!\d)'
$html = [regex]::Replace($html, $versionPattern, $Version)
$html = [regex]::Replace($html, '(?<=<code class="sha-value">)[0-9A-Fa-f]{64}(?=</code>)', $newSha)

# --- downloads + hero assets ------------------------------------------------
$downloads = Join-Path $root "downloads"
$installerDest = Join-Path $downloads $installerName
$portableDest = ""
if ($Portable -ne "") {
    $portablePath = (Resolve-Path $Portable).Path
    $portableName = Split-Path $portablePath -Leaf
    if ($portableName -ne "BetterFlix-v$Version-WIN.rar") {
        Fail "Portable archive '$portableName' does not match BetterFlix-v$Version-WIN.rar"
    }
    $portableDest = Join-Path $downloads $portableName
}

$assets = Join-Path $root "assets"
$oldTall = Join-Path $assets "app-windows-$oldVersion-tall.jpg"
$newTall = Join-Path $assets "app-windows-$Version-tall.jpg"
$oldMobile = Join-Path $assets "app-windows-$oldVersion.jpg"
$newMobile = Join-Path $assets "app-windows-$Version.jpg"

if ($DryRun) {
    Write-Host "Dry run for $Version (previous $oldVersion)"
    Write-Host "  SHA-256: $oldSha -> $newSha"
    Write-Host "  notes:   $($items.Count)"
    Write-Host "  log:     What changed in $Version / Windows - $date"
    Write-Host "  install: $installerName"
    if ($portableDest -ne "") { Write-Host "  portable: $(Split-Path $portableDest -Leaf)" }
    Write-Host "  assets:  $(Test-Path $oldTall) / $(Test-Path $oldMobile)"
    exit 0
}

if (-not (Test-Path $downloads)) { New-Item -ItemType Directory -Path $downloads | Out-Null }
if ($installerPath -ne (Resolve-Path -LiteralPath $installerDest -ErrorAction SilentlyContinue)) {
    Copy-Item $installerPath $installerDest -Force
}
if ($portableDest -ne "") {
    Copy-Item $portablePath $portableDest -Force
}

if (Test-Path $oldTall) {
    Copy-Item $oldTall $newTall -Force
    Remove-Item $oldTall -Force
} else {
    Write-Host "WARN: $oldTall missing - hero stays on the previous image" -ForegroundColor Yellow
}
if (Test-Path $oldMobile) {
    Copy-Item $oldMobile $newMobile -Force
    Remove-Item $oldMobile -Force
} else {
    Write-Host "WARN: $oldMobile missing - mobile hero stays on the previous image" -ForegroundColor Yellow
}

[System.IO.File]::WriteAllText($indexPath, $html, $utf8NoBom)
Write-Host "index.html: $oldVersion -> $Version, SHA updated"

# --- manifests (versionWin.json + builds.json) -------------------------------
Push-Location $root
try {
    & (Join-Path $root "release.ps1") -Version $Version -Changelog $Summary -Installer $installerDest
    # $LASTEXITCODE is $null for a plain PowerShell script call, and
    # "$null -ne 0" is true in PowerShell - only fail on a real exit code.
    if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) { Fail "release.ps1 failed" }
} finally {
    Pop-Location
}

# --- commit + push ----------------------------------------------------------
Push-Location $root
try {
    $changes = git status --porcelain
    if ([string]::IsNullOrWhiteSpace($changes)) {
        Write-Host "No changes to commit."
    } else {
        git add -A
        $message = "Release ${Version}: $($items[0].Title)"
        git commit -m $message | Out-Null
        Write-Host "Committed: $message"
        if (-not $NoPush) {
            git push
            Write-Host "Pushed to GitHub. Pages needs ~1-5 min for the large downloads."
        } else {
            Write-Host "NoPush set - commit is local only."
        }
    }
} finally {
    Pop-Location
}

# --- announce the update in the Lobby ---------------------------------------
# Posts as the admin account using the Firebase CLI login (project owner),
# because the release machine has no admin password. Never blocks a release.
if ($SkipSocial) {
    Write-Host "SkipSocial: no Lobby announcement."
} elseif (-not (Get-Command firebase -ErrorAction SilentlyContinue)) {
    Write-Host "WARN: firebase CLI not found - Lobby announcement skipped." -ForegroundColor Yellow
} else {
    try {
        $socialLines = ($items | ForEach-Object { "- $($_.Title): $($_.Text)" }) -join "`n"
        $socialText = "BetterFlix $Version ist da!`n`n$socialLines`n`nWebsite: https://cflixdev-projects.github.io/betterflix-site/`nWindows-Download: https://cflixdev-projects.github.io/betterflix-site/downloads/$installerName"
        $socialPost = [ordered]@{
            uid          = "PtWRtY1Nq4VWJDidCZzOHqv2vMp2"
            text         = $socialText
            createdAt    = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            likeCount    = 0
            commentCount = 0
            viewCount    = 0
        } | ConvertTo-Json -Depth 4
        $socialTmp = Join-Path ([System.IO.Path]::GetTempPath()) "bfx-lobby-announcement.json"
        [System.IO.File]::WriteAllText($socialTmp, $socialPost, $utf8NoBom)
        firebase database:push /social/posts $socialTmp --project betterflix-aliases --instance betterflix-aliases-default-rtdb | Out-Null
        Remove-Item $socialTmp -Force -ErrorAction SilentlyContinue
        Write-Host "Lobby: update announcement posted as admin."
    } catch {
        Write-Host "WARN: Lobby announcement failed - the release itself is live." -ForegroundColor Yellow
    }
}

# --- keep downloads/ small ---------------------------------------------------
# Only the newest five versions of each platform stay in the repo. Older
# installers, portable archives and APKs move to GitHub Releases. This runs
# after the release commit, so a failed upload never blocks the release.
if (-not $NoPush) {
    Write-Host ""
    Write-Host "Archiving old downloads to GitHub Releases ..."
    & (Join-Path $root "archive-downloads.ps1") -Keep 5 -Apply -Prune
    if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        Write-Host "WARN: archiving old downloads failed - the release itself is live." -ForegroundColor Yellow
    }
}

$sizeMb = [math]::Round((Get-Item $installerDest).Length / 1MB, 1)
Write-Host ""
Write-Host "Done: BetterFlix $Version ($sizeMb MB)"
Write-Host "  installer: https://cflixdev-projects.github.io/betterflix-site/downloads/$installerName"
Write-Host "  SHA-256:   $newSha"
