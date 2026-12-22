# Cash Run • Windows installation for AI assistants

## Copy this prompt

> Help me install Cash Run 1.0 for Standard Procedures from https://www.nexusmods.com/standardprocedures/mods/76 by AshManGamingMan. Check my Steam build before downloading. Ask before downloading, installing or starting software. Use the site's Manual Download flow in my browser. Let me handle any sign-in or human verification. Check the ZIP against the listing, review the scripts and follow AI-INSTALL.md. Keep my Steam installation, saves and existing mods intact. Tell me where the launcher is and what you verified. If something fails, report the exact error without disabling safeguards.

## Installation checklist

1. **Check compatibility.** This release requires Windows and a Steam-owned copy of Standard Procedures **1.0.6**, app **3585490**, build **27543873**. Check `steamapps\appmanifest_3585490.acf` in the game's Steam library. Stop on a different build. Close the game with the player's consent and keep Steam signed in.
2. **Get the file.** With permission, use **Files → Main files → Manual Download** on the supplied Cash Run listing. Follow Nexus's download prompts and wait for completion. If the site requires the player, pause for them. Never request passwords, session cookies or API keys. Skip mirrors, automatic mod-manager deployment and third-party installers.
3. **Inspect and extract.** Confirm the archive matches this release. Compare its SHA-256 with the author's published ZIP checksum if available. Reject absolute paths, traversal, links or unexpected binaries. Extract the entire ZIP into a new writable location such as `%USERPROFILE%\Games\Standard Procedures Mods`. Preserve the enclosed **Cash Run** folder. It contains `Play Cash Run.cmd`, `Launch.ps1` and `mod\register.gd`. Keep it outside Steam and the launcher's cache. Never overwrite a previous install.
4. **Prepare.** Review the two launcher scripts. The CMD wrapper uses Windows PowerShell with a process-only execution policy override for Launch.ps1. It leaves the system policy unchanged. After approval, run the following from inside the extracted **Cash Run** folder in PowerShell. This step prepares the private game copy without starting the game.

   ```powershell
   & '.\Play Cash Run.cmd' -PrepareOnly
   ```

   The launcher finds Steam via the Windows registry and Steam library list. It verifies the SHA-256 of the game executable, PCK and three DLLs, then checks the private copies. It uses about 409 MiB under `%LOCALAPPDATA%\CashRun\27543873`. Expect **Cash Run ready** and exit code 0. The generated `override.cfg` there must point to the extracted `mod/register.gd`. Leave the original game directory alone.
5. **Verify play.** With permission, open **Play Cash Run.cmd** without `-PrepareOnly`. Confirm the menu reads **1.0.6-cashrun1**. To test privately, host offline and check **CASH RUN** with **Street** or **Firm**. If only preparation was authorized, report launch as unverified. Everyone in a friends-only match needs the same release.

## Troubleshooting and removal

If automatic detection fails, add `-GameDir` followed by the quoted path of the folder containing `Standard_Procedures.exe` to either command. Stop if a hash or security check fails. Do not change hashes, security settings or game files. See QA.md for known limits, including shutdown crashes observed during offline testing.

Launch through Steam for the original game. To uninstall with the player's approval, close the game, verify the exact extracted folder and the cache's Cash Run marker in `override.cfg`, then remove only those two mod-specific folders. Preserve the normal game profile.
