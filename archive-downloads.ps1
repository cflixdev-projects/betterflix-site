# Archive old BetterFlix downloads as GitHub releases.
#
#   .\archive-downloads.ps1 -Keep 5                  # show what would move
#   .\archive-downloads.ps1 -Keep 5 -Apply           # create releases + upload assets
#   .\archive-downloads.ps1 -Keep 5 -Apply -Prune    # also update builds.json and delete local files
#
# The newest -Keep versions of each platform stay in downloads/. Older builds
# go to one release per version:
#
#   v1.1.20-win      BetterFlix 1.1.20 for Windows   (installer + portable RAR)
#   v1.0.7-android   BetterFlix 1.0.7 for Android   (APK)
#
# The newest Windows build also gets a release so the Releases page shows the
# current version as "Latest" instead of an archived one.
param(
    [int]$Keep = 5,
    [switch]$Apply,
    [switch]$Prune,
    [switch]$SkipLatest,
    [switch]$NoPush
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$downloads = Join-Path $root "downloads"
$owner = "cflixdev-projects"
$repo = "betterflix-site"
$api = "https://api.github.com/repos/$owner/$repo"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Fail([string]$message) {
    Write-Host "ERROR: $message" -ForegroundColor Red
    exit 1
}

function Info([string]$message) {
    Write-Host $message
}

if ($Keep -lt 1) { Fail "-Keep must be at least 1" }
if ($Prune -and -not $Apply) { Fail "-Prune needs -Apply so the files are uploaded first" }
if (-not (Test-Path $downloads)) { Fail "downloads/ is missing" }

# --- inventory ---------------------------------------------------------------
$exe = @{}
$rar = @{}
$apk = @{}
Get-ChildItem $downloads -File | ForEach-Object {
    if ($_.Name -match '^BetterFlix-Setup-(\d+\.\d+\.\d+)\.exe$') {
        $exe[$Matches[1]] = $_.FullName
    } elseif ($_.Name -match '^BetterFlix-v(\d+\.\d+\.\d+)-WIN\.rar$') {
        $rar[$Matches[1]] = $_.FullName
    } elseif ($_.Name -match '^betterflix-(\d+\.\d+\.\d+)\.apk$') {
        $apk[$Matches[1]] = $_.FullName
    }
}

function Sort-Versions($values) {
    return @($values | Sort-Object -Unique | Sort-Object { [version]$_ })
}

$winVersions = Sort-Versions (@($exe.Keys) + @($rar.Keys))
$apkVersions = Sort-Versions @($apk.Keys)
if ($winVersions.Count -eq 0) { Fail "No Windows builds found in downloads/" }

$archiveWin = @()
if ($winVersions.Count -gt $Keep) {
    $archiveWin = @($winVersions | Select-Object -First ($winVersions.Count - $Keep))
}
$archiveApk = @()
if ($apkVersions.Count -gt $Keep) {
    $archiveApk = @($apkVersions | Select-Object -First ($apkVersions.Count - $Keep))
}
$latestWin = @($winVersions | Select-Object -Last 1)[0]

function New-ReleaseBody([string]$platform, [string]$version, [string[]]$files) {
    $lines = @()
    if ($platform -eq "windows") {
        $lines += "Windows build of BetterFlix $version."
        $lines += ""
        $lines += "**Installer** - choose *all users* (Program Files, admin once) or *just me* (no admin). Start Menu entry, optional Desktop shortcut, clean uninstaller."
        $lines += ""
        $lines += "**Portable** - extract the RAR anywhere and run ``AppflixQt.exe``; keep the Qt DLLs beside it."
        $lines += ""
    } else {
        $lines += "Android build of BetterFlix $version."
        $lines += ""
        $lines += "Install the APK manually and allow unknown sources."
        $lines += ""
    }
    foreach ($file in $files) {
        $name = Split-Path $file -Leaf
        $sha = (Get-FileHash $file -Algorithm SHA256).Hash.ToLowerInvariant()
        $lines += "``$name``"
        $lines += "SHA-256: ``$sha``"
        $lines += ""
    }
    if ($platform -eq "windows") {
        $lines += "Windows 10/11, 64-bit. Not code-signed yet: SmartScreen may ask you to confirm the first launch."
    } else {
        $lines += "Android. Not from the Play Store, so install it manually."
    }
    return ($lines -join "`n")
}

# --- work items --------------------------------------------------------------
$items = @()
foreach ($version in $archiveApk) {
    $items += [pscustomobject]@{
        Platform = "android"
        Version  = $version
        Tag      = "v$version-android"
        Name     = "BetterFlix $version for Android"
        Files    = @($apk[$version])
        Latest   = $false
    }
}
foreach ($version in $archiveWin) {
    $files = @()
    if ($exe.ContainsKey($version)) { $files += $exe[$version] }
    if ($rar.ContainsKey($version)) { $files += $rar[$version] }
    $items += [pscustomobject]@{
        Platform = "windows"
        Version  = $version
        Tag      = "v$version-win"
        Name     = "BetterFlix $version for Windows"
        Files    = $files
        Latest   = $false
    }
}
if (-not $SkipLatest) {
    $files = @()
    if ($exe.ContainsKey($latestWin)) { $files += $exe[$latestWin] }
    if ($rar.ContainsKey($latestWin)) { $files += $rar[$latestWin] }
    $items += [pscustomobject]@{
        Platform = "windows"
        Version  = $latestWin
        Tag      = "v$latestWin-win"
        Name     = "BetterFlix $latestWin for Windows"
        Files    = $files
        Latest   = $true
    }
}

# --- plan --------------------------------------------------------------------
$moveFiles = @()
foreach ($item in $items) {
    if ($item.Latest) { continue }
    $moveFiles += $item.Files
}
$moveBytes = 0
foreach ($file in $moveFiles) { $moveBytes += (Get-Item $file).Length }
$keepFiles = @(Get-ChildItem $downloads -File | Where-Object { $moveFiles -notcontains $_.FullName })

Info "Keep:    $Keep newest Windows + $Keep newest Android versions in downloads/"
Info "Windows: $($winVersions[0]) .. $($winVersions[-1]) - archiving $($archiveWin.Count)"
Info "Android: $($apkVersions[0]) .. $($apkVersions[-1]) - archiving $($archiveApk.Count)"
Info "Latest:  $latestWin gets a release so GitHub shows it as Latest"
Info ""
foreach ($item in $items) {
    $names = ($item.Files | ForEach-Object { Split-Path $_ -Leaf }) -join ", "
    Info ("  {0,-18} {1}  [{2}]" -f $item.Tag, $item.Name, $names)
}
Info ""
Info ("Move out of the repo: {0} files, {1:N1} MB" -f $moveFiles.Count, ($moveBytes / 1MB))
Info ("Keep in the repo:     {0} files, {1:N1} MB" -f $keepFiles.Count, (($keepFiles | Measure-Object Length -Sum).Sum / 1MB))
Info ""

if (-not $Apply) {
    Info "Dry run only. Add -Apply to create the releases and upload the files."
    exit 0
}

# --- GitHub auth -------------------------------------------------------------
$credential = "protocol=https`nhost=github.com`n`n" | git credential fill 2>$null
$passwordLine = $credential | Where-Object { $_ -like 'password=*' } | Select-Object -First 1
if (-not $passwordLine) { Fail "No GitHub credential found (git credential fill)" }
$script:token = $passwordLine -replace '^password=', ''

function Invoke-Api {
    param(
        [string]$Method = "GET",
        [string]$Path,
        $Body = $null
    )
    $params = @{
        Method  = $Method
        Uri     = "$api$Path"
        Headers = @{
            Authorization = "Bearer $script:token"
            "User-Agent"  = "betterflix-archive"
            Accept        = "application/vnd.github+json"
        }
    }
    if ($null -ne $Body) {
        $params.Body = ($Body | ConvertTo-Json -Depth 6)
        $params.ContentType = "application/json"
    }
    return Invoke-RestMethod @params
}

function Get-Release([string]$tag) {
    try {
        return Invoke-Api -Path "/releases/tags/$tag"
    } catch {
        $code = 0
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 404) { return $null }
        throw
    }
}

function Set-Release([string]$tag, [string]$name, [string]$body, [bool]$latest, $existing) {
    $payload = @{
        tag_name         = $tag
        target_commitish = "main"
        name             = $name
        body             = $body
        draft            = $false
        prerelease       = $false
        make_latest      = $(if ($latest) { "true" } else { "false" })
    }
    if ($null -eq $existing) {
        return Invoke-Api -Method Post -Path "/releases" -Body $payload
    }
    return Invoke-Api -Method Patch -Path "/releases/$($existing.id)" -Body $payload
}

function Get-Assets([long]$releaseId) {
    return @(Invoke-Api -Path "/releases/$releaseId/assets?per_page=100")
}

function Upload-Asset([long]$releaseId, [string]$path) {
    $name = Split-Path $path -Leaf
    $size = (Get-Item $path).Length
    $url = "https://uploads.github.com/repos/$owner/$repo/releases/$releaseId/assets?name=$([uri]::EscapeDataString($name))"
    Info ("  upload {0} ({1:N1} MB)" -f $name, ($size / 1MB))
    $attempt = 0
    while ($true) {
        $attempt++
        $output = & curl.exe -sS --fail-with-body -X POST `
            -H "Authorization: Bearer $script:token" `
            -H "Content-Type: application/octet-stream" `
            --data-binary "@$path" $url 2>&1
        if ($LASTEXITCODE -eq 0) { break }
        if ($attempt -ge 3) { Fail "Upload failed for $name after $attempt attempts`: $output" }
        Info "  retry $attempt for $name..."
        Start-Sleep -Seconds 5
    }
    $asset = $output | ConvertFrom-Json
    if ($asset.size -ne $size) {
        Fail "Uploaded size mismatch for $name ($($asset.size) != $size)"
    }
    Info ("  ok {0} ({1:N0} bytes)" -f $asset.name, $asset.size)
}

function Sync-Release($item) {
    $body = New-ReleaseBody $item.Platform $item.Version $item.Files
    $existing = Get-Release $item.Tag
    $release = Set-Release $item.Tag $item.Name $body $item.Latest $existing
    if ($null -eq $existing) {
        Info "Created $($item.Tag)"
    } else {
        Info "Updated $($item.Tag)"
    }

    $assets = Get-Assets $release.id
    foreach ($file in $item.Files) {
        $name = Split-Path $file -Leaf
        $size = (Get-Item $file).Length
        $asset = $assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
        if ($null -ne $asset -and $asset.size -eq $size) {
            Info "  keep $name"
            continue
        }
        if ($null -ne $asset) {
            Info ("  replace {0} (release {1:N0} bytes, local {2:N0} bytes)" -f $name, $asset.size, $size)
            Invoke-Api -Method Delete -Path "/releases/assets/$($asset.id)" | Out-Null
        }
        Upload-Asset $release.id $file
    }
}

foreach ($item in $items) {
    Sync-Release $item
}

# --- verify every asset ------------------------------------------------------
Info ""
Info "Verifying release assets..."
$failures = 0
foreach ($item in $items) {
    $release = Get-Release $item.Tag
    if ($null -eq $release) { Fail "Release $($item.Tag) disappeared" }
    $assets = Get-Assets $release.id
    foreach ($file in $item.Files) {
        $name = Split-Path $file -Leaf
        $size = (Get-Item $file).Length
        $asset = $assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
        if ($null -eq $asset -or $asset.size -ne $size) {
            Write-Host "  MISSING/WRONG: $($item.Tag)/$name" -ForegroundColor Red
            $failures++
        } else {
            Info ("  ok {0}/{1} ({2:N0} bytes)" -f $item.Tag, $name, $asset.size)
        }
    }
}
if ($failures -gt 0) { Fail "$failures asset(s) failed verification - nothing was deleted" }

if (-not $Prune) {
    Info ""
    Info "Uploads verified. Re-run with -Apply -Prune to update builds.json and delete the local files."
    exit 0
}

# --- update builds.json ------------------------------------------------------
Info ""
Info "Updating builds.json links for archived builds..."
$registryPath = Join-Path $root "builds.json"
$registry = Get-Content $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json
$changed = 0
foreach ($item in $items) {
    if ($item.Latest -or $item.Platform -ne "windows") { continue }
    $installer = $item.Files | Where-Object { $_ -like "*.exe" } | Select-Object -First 1
    if (-not $installer) { continue }
    $fileName = Split-Path $installer -Leaf
    $url = "https://github.com/$owner/$repo/releases/download/$($item.Tag)/$fileName"
    foreach ($build in $registry.builds) {
        if ($build.platform -eq "windows" -and $build.version -eq $item.Version) {
            if ($build.file -ne $url) {
                $build.file = $url
                $changed++
            }
        }
    }
}
$registry.updated = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$registryJson = $registry | ConvertTo-Json -Depth 12
[System.IO.File]::WriteAllText($registryPath, $registryJson, $utf8NoBom)
Info "  $changed build link(s) updated"

# --- delete local files ------------------------------------------------------
Info ""
Info "Removing archived files from downloads/..."
foreach ($file in $moveFiles) {
    $relative = $file.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/'
    Info "  remove $relative"
    Remove-Item -LiteralPath $file -Force
}

Push-Location $root
try {
    $changes = git status --porcelain
    if ([string]::IsNullOrWhiteSpace($changes)) {
        Info "No changes to commit."
        exit 0
    }
    git add -A
    if ($LASTEXITCODE -ne 0) { Fail "git add failed" }
    $message = "Archive old downloads to GitHub Releases (keep newest $Keep)"
    git commit -m $message | Out-Null
    if ($LASTEXITCODE -ne 0) { Fail "git commit failed" }
    Info "Committed: $message"
    if ($NoPush) {
        Info "NoPush set - commit is local only."
    } else {
        git push
        if ($LASTEXITCODE -ne 0) { Fail "git push failed" }
        Info "Pushed. GitHub Pages will drop the archived files in a few minutes."
    }
} finally {
    Pop-Location
}

Info ""
Info "Done. Archived $($moveFiles.Count) files ($([math]::Round($moveBytes / 1MB, 1)) MB)."
