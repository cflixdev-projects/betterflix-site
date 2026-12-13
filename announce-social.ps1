# Posts an update announcement to the Lobby feed as the admin account.
# Uses the Firebase CLI login (project owner) - no admin password needed.
#
#   .\announce-social.ps1 -Title "BetterFlix 1.1.27 ist da!" `
#       -Notes "FilmPalast matching: titles with : & ' now resolve correctly" `
#       -Platform Windows `
#       -DownloadUrl "https://cflixdev-projects.github.io/betterflix-site/downloads/BetterFlix-Setup-1.1.27.exe"
#
# Called automatically by publish.ps1 and publish-android.ps1.
param(
    [Parameter(Mandatory = $true)][string]$Title,
    [string[]]$Notes = @(),
    [ValidateSet("Windows", "Android")][string]$Platform = "Windows",
    [string]$DownloadUrl = "",
    [string]$SiteUrl = "https://cflixdev-projects.github.io/betterflix-site/",
    [string]$AdminUid = "PtWRtY1Nq4VWJDidCZzOHqv2vMp2",
    [string]$Project = "betterflix-aliases",
    [string]$Database = "betterflix-aliases-default-rtdb",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command firebase -ErrorAction SilentlyContinue)) {
    throw "firebase CLI not found - log in with 'firebase login' first"
}

$lines = @($Title, "")
foreach ($note in $Notes) {
    if ($note.Trim()) { $lines += "- $($note.Trim())" }
}
if ($Notes.Count -gt 0) { $lines += "" }
$lines += "Website: $SiteUrl"
if ($DownloadUrl) { $lines += "$Platform-Download: $DownloadUrl" }

$post = [ordered]@{
    uid          = $AdminUid
    text         = ($lines -join "`n")
    createdAt    = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    likeCount    = 0
    commentCount = 0
    viewCount    = 0
} | ConvertTo-Json -Depth 4

if ($DryRun) {
    Write-Host "Dry run - would post to /social/posts:"
    Write-Host $post
    exit 0
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) "bfx-lobby-announcement.json"
[System.IO.File]::WriteAllText($tmp, $post, (New-Object System.Text.UTF8Encoding($false)))
try {
    firebase database:push /social/posts $tmp --project $Project --instance $Database | Out-Null
    Write-Host "Lobby: announced '$Title'."
} finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
}
