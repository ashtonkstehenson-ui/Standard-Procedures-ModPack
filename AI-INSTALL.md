# Install Cash Run 1.0 from GitHub

This guide covers the [GitHub release](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.0). The identical player ZIP also contains a guide for the Nexus Mods listing. Use the download source the player selected. Never switch sites to bypass a warning.

## Prompt to copy

> Help me install Cash Run 1.0 for Standard Procedures from https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.0. Check my Windows Steam build first. Ask before downloading, installing or launching anything. Read the release and security notes, then use the named Cash-Run-1.0.zip asset. Check its SHA-256 against 318FF75EABEBF20DCC73044457B84BDE6733E930A33BFA5D115A9C8A987D8E14. Review the archive and launcher scripts before running anything. Follow the repository's AI-INSTALL.md. Keep my Steam files, saves, system settings and other mods intact. Stop on any mismatch, quarantine or security warning. Tell me where the launcher is and which checks passed.

## Checklist for the assistant

1. **Check the game.** Locate `steamapps\appmanifest_3585490.acf` in the player's Steam library. Confirm Windows and build ID `27543873` for game version `1.0.6`. Stop for other builds. Ask before closing the game. Leave Steam signed in.
2. **Explain the status.** At publication, Nexus placed this same ZIP in quarantine and a review was requested. See the [Nexus Files tab](https://www.nexusmods.com/standardprocedures/mods/76?tab=files). Make the player aware before requesting approval. Respect their security controls and any download restrictions.
3. **Identify the exact file.** On the [v1.0 release](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.0) under Assets, select `Cash-Run-1.0.zip` (20,813 bytes). Avoid the automatic source archives. Use the player's approved download location. No credentials, API keys or other software are required for the public release.
4. **Check the file before extraction.** In PowerShell, set `$zip` to the actual downloaded archive path. Compute its SHA-256 and compare it with [SHA256SUMS](SHA256SUMS). A match confirms file identity only.

   ```powershell
   $expected = '318FF75EABEBF20DCC73044457B84BDE6733E930A33BFA5D115A9C8A987D8E14'
   if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $expected) {
       throw 'Cash Run ZIP checksum mismatch. Stop installation.'
   }
   ```

5. **Inspect and extract.** Expect the twelve files in [Cash Run](Cash%20Run). Reject absolute paths, traversal, links, duplicate names or unexpected files. Extract into an empty, writable folder outside Steam and outside the cache. Never overwrite a previous installation. Leave the game executable and its libraries in Steam.
6. **Review the launchers.** Read [Play Cash Run.cmd](Cash%20Run/Play%20Cash%20Run.cmd) and [Launch.ps1](Cash%20Run/Launch.ps1). Explain the process-only PowerShell execution policy override and the separate 409 MiB cache. Do not change system policy, request elevation, create antivirus exclusions or disable protections.
7. **Prepare with approval.** From the extracted `Cash Run` folder run the following in PowerShell.

   ```powershell
   & '.\Play Cash Run.cmd' -PrepareOnly
   ```

   Require exit code 0 and the message `Cash Run ready`. Check that `%LOCALAPPDATA%\CashRun\27543873\override.cfg` points to this copy of `mod/register.gd`. If Steam detection fails, see [the game path option](Cash%20Run/README.md#files-and-compatibility). Stop on any failed hash or existing cache conflict.
8. **Verify only what was authorized.** With permission, open `Play Cash Run.cmd` and confirm `1.0.6-cashrun1` in the menu. Host offline and look for CASH RUN, Street and Firm. Report the launcher path, checksum result, preparation status, launch status and any error. A successful preparation alone does not verify gameplay.

For removal and known limits see [the player guide](Cash%20Run/README.md) and [test notes](Cash%20Run/QA.md).
