# BetterFlix - website

Static one-page site for the BetterFlix Windows client.

- `index.html`, `styles.css`, `main.js`
- `assets/` - app icon, favicons, Open Graph card
- Published with GitHub Pages from `main` (root)

## Releasing a Windows build

1. Copy the new installer and portable archive into `downloads/`.
2. Run the helper, which updates `versionWin.json` (version, URL, SHA-256 and
   the changelog text shown in the in-app update popup) and adds the build to
   `builds.json` as active, deprecating the previous one:

   ```powershell
   .\release.ps1 -Version 1.1.7 -Changelog "Softer shadows, larger type" `
                 -Installer .\downloads\BetterFlix-Setup-1.1.7.exe
   ```

3. Update the version strings, download links, installer SHA-256 and file sizes
   in `index.html` (hero, stats, download section and the JSON-LD block).
4. `git add -A; git commit -m "Release 1.1.7"; git push`

The `changelog` field in `versionWin.json` is what the EXE shows in its update
dialog - keep it short and user-facing. `builds.json` controls the admin panel
and the deprecation nudge for old versions.

The application source lives in a separate private repository.
