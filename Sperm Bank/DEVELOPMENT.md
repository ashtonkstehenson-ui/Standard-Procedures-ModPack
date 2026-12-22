# Developer notes for the original bank conversion

For development, use one checkout of the [Standard Procedures ModPack repository](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/tree/main) with the sibling folders `Cash Run` and `Sperm Bank`. Run the examples below from the repository root in PowerShell. The original v1.2.0 source snapshot predates this layout. The player packages are ready to play without these steps.

### Prepare the map

Choose one way to populate `Sperm Bank\Local` before launching the map from source.

- Copy the complete `Local` folder from a verified combined portable release into `Sperm Bank`. This path requires no conversion tools. The launcher verifies the 106 required files against `Sperm Bank\cache.json`.
- To rebuild from your own [Workshop subscription](https://steamcommunity.com/sharedfiles/filedetails/?id=3125601941), use the Windows Python launcher and Python 3.12 x64. Allow about 2 GB for conversion. Check `py -3.12 --version` and review `Sperm Bank\requirements.txt`. Run `& '.\Sperm Bank\Prepare Map.cmd'`. It asks before downloading missing packages into the local `.venv`. If detection fails, drag `steamapps\workshop\content\518150\3125601941\map.ilfw` onto the script. The supported input SHA-256 is `38D43E340A52AE3DDA514F109272788295F90A853D475467A36390B3E31E0ACD`. Wait for **Verified all 106 map files**. An existing `Local` folder is checked without running conversion.

### Test the combined source

The combined launcher reads `Sperm Bank\mod` and checks the six sibling `Cash Run\mod` files against `Sperm Bank\cash-run.json`. The first command prepares the local copy without starting the game. The second launches both modes.

```powershell
& '.\Sperm Bank\Play Cash Run on Sperm Bank.cmd' -PrepareOnly
& '.\Sperm Bank\Play Cash Run on Sperm Bank.cmd'
```

Use `& '.\Sperm Bank\Play Sperm Bank.cmd'` for Bank Raid alone. For a custom Steam library, append `-GameDir 'X:\SteamLibrary\steamapps\common\Standard Procedures'` to the appropriate source command. The combined command also accepts `-CashRunDir` pointing at another local folder containing `mod`. These wrappers use a process-only PowerShell execution policy override and separate caches under `%LOCALAPPDATA%\SPBankRaid`.

See the [installer build instructions](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/blob/main/Sperm%20Bank/installer/README.md) and [offline checks](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/blob/main/Cash%20Run/QA.md#repeat-an-offline-check).
