# Install the 1.13.1 Workshop edition

Use the supplied 1.13.1 archive or setup program. This is a separate build for Windows Steam build 27607833. Keep both the original game and previous mod folders intact. For a fresh download, open the [1.13.1 release](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/tag/v1.13.1) and select **Assets**. No GitHub account is required.

## Instructions for an assistant

1. Ask the owner before downloading or installing software. Use the provided files or download `SHA256SUMS.txt` and one of `Cash-Run-Map-Pack-1.13.1-Setup.exe` or `Cash-Run-Map-Pack-1.13.1.zip` from the release. Prefer the setup EXE. If the owner already downloaded the full 1.13.1 source archive, it can restore the four compressed scenes after complete extraction. The player ZIP checksum applies only to the named player ZIP. Compare the selected file’s SHA-256 with its line in the checksum file using PowerShell `Get-FileHash -Algorithm SHA256`. Stop on a mismatch.
2. Close the game normally before the first launch. If the owner has a session open, let them save and exit first. Keep Steam open.
3. Choose either the 1.13.1 setup program or the ZIP. For a portable copy, extract the entire ZIP into a new writable folder outside Steam. Allow about 3 GiB per copy plus temporary space. Use **Play Cash Run.cmd** in that extracted folder. Do not run it from an archive preview.
4. Select the existing Standard Procedures game directory if prompted. No replacement Steam files, Workshop subscription, other game or separate mod loader is required. The launcher prepares its private game copy and wardrobe.
5. Check for **13 MAPS** on the title screen, open a private offline lobby and select Gun Game. Phil's Tower, Phil's Saloon, Phil's House, Professional, Train Heist and Phil's Gas should be the first six rows. Everyone playing together needs protocol `1.0.7-cr13maps1130`.

If a file is missing, extract a fresh copy and check the supplied hash again. Never copy files into the Steam folder. To remove this version, delete only its individual mod folder and its specific shortcut when the game has closed. The separate Workshop profile keeps the player's settings.

For a 1.13.0 launcher reporting a missing `Intruder Maps/Maps/gas/scene.bin`, use the 1.13.1 setup or a new fully extracted folder. Keep `installer/scenes` intact. Play.exe restores the four affected maps offline and checks their SHA-256 values. Keep the old folder separate. A standalone Play.exe cannot supply the game content.
