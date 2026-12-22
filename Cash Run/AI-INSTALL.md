# Cash Run 1.1.0 installation for AI assistants

## Copy this prompt

> Help me set up Cash Run 1.1.0 from https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.1.0. Ask before downloading, installing, subscribing or launching anything. For Sperm Bank, use the combined Sperm-Bank-1.1.0.zip. For standalone Street and Firm, use Cash-Run-1.1.0.zip. Follow the matching AI-INSTALL.md, compare the ZIP to SHA256SUMS.txt and review the launcher scripts before running. Leave my Steam installation and other mods intact. Stop on security warnings or mismatches. Report the launcher path and the checks that passed.

## Choose one package

- **Sperm Bank** — use the combined **Sperm-Bank-1.1.0.zip**. See [the map's AI guide](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.1.0/AI-INSTALL.md). Reuse the player's verified `Local` folder from 1.0.0 or follow the map's own conversion instructions. The combined package already includes Cash Run. Keep the two `mod` directories separate. Use **Play Cash Run on Sperm Bank.cmd** and check for **1.0.6-bankcash1**.
- **Street and Firm only** — use **Cash-Run-1.1.0.zip**. Use **Play Cash Run.cmd** and check for **1.0.6-cashrun1**. The next steps cover this standalone package.

## Standalone checklist

1. Confirm Windows, Steam app 3585490 and build 27543873 (Standard Procedures 1.0.6). Check the player's Steam library manifest. Ask before closing the game and keep Steam signed in.
2. Use the named GitHub release asset. Compare `Get-FileHash -Algorithm SHA256` against SHA256SUMS.txt for that exact file. GitHub's automatic source archives differ. A matching checksum identifies the release and does not certify safety. Inspect the archive before extracting. Reject unsafe paths, links, duplicates and unexpected binaries. Never use another source to bypass a security warning.
3. Extract the entire **Cash Run** folder to a new writable location outside Steam and its cache. Review Play Cash Run.cmd and Launch.ps1. The wrapper uses a process-only execution policy override. The launcher checks five game files and prepares a separate 409 MiB copy in `%LOCALAPPDATA%\CashRun\27543873`. Never disable system safeguards.
4. With permission, run the following from the extracted folder in PowerShell.

   ```powershell
   & '.\Play Cash Run.cmd' -PrepareOnly
   ```

   Require exit code 0 and **Cash Run ready**. Check the override.cfg in the cache points to the extracted mod/register.gd. Stop on a conflict. If Steam detection fails, see README.md for the GameDir option.
5. With permission, run **Play Cash Run.cmd**. Verify the version and confirm CASH RUN, Street and Firm in the offline host menu. If preparation alone was approved, report gameplay as unverified. All friends must run the same launcher. See QA.md for the unverified multiplayer and shutdown issue.

Launch normally from Steam to return to the original game. Remove only the verified extracted folder and its own cache with the player's approval. Keep game settings, saves and other mods intact.
