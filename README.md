# BetterFlix - website

Static one-page site for the BetterFlix Windows client.

- `index.html`, `styles.css`, `main.js`
- `assets/` - app icon, favicons, Open Graph card
- Published with GitHub Pages from `main` (root)

## Releasing a Windows build

The project release script builds and publishes everything in one command:

```powershell
.\release.ps1 -Bump patch -Notes "Title|Description"
```

`-Bump` is `patch` (1.1.25 -> 1.1.26), `minor` (1.1.25 -> 1.2.0) or `major`
(1.1.25 -> 2.0.0). It updates the app version, builds the installer and
portable archive, pushes the app repo and calls `publish.ps1` here, which
updates `index.html`, `versionWin.json` and `builds.json`, then commits and
pushes the site.

`publish.ps1` can also be called directly with `-Version`, `-Notes`,
`-Installer` and `-Portable`.

## Downloads

`downloads/` keeps the newest five versions of each platform. Older installers,
portable archives and APKs are archived automatically as GitHub Releases
(`v1.1.20-win`, `v1.0.7-android`, ...). `archive-downloads.ps1` uploads them,
points the old `builds.json` entries at the release assets and removes the
local files. Run it manually with `-Keep 5` (dry run) or `-Keep 5 -Apply
-Prune`.

The `changelog` field in `versionWin.json` is what the EXE shows in its update
dialog - keep it short and user-facing. `builds.json` controls the admin panel
and the deprecation nudge for old versions.

The application source lives in a separate private repository.
