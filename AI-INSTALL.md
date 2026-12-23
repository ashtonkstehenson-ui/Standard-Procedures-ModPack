# Install the 1.13.0 Workshop edition

Use the supplied 1.13.0 archive or setup program. This is a separate build for Windows Steam build 27607833. Keep both the original game and previous mod folders intact. For a fresh download, use the invited player’s GitHub account and open the repository’s **Releases → v1.13.0 → Assets**.

## Instructions for an assistant

1. Ask the owner before downloading or installing software. Use the provided files or download `SHA256SUMS.txt` and one of `Cash-Run-Map-Pack-1.13.0-Setup.exe` or `Cash-Run-Map-Pack-1.13.0.zip` from the release. Skip the automatically generated source archives. Compare the selected file’s SHA-256 with its line in the checksum file using PowerShell `Get-FileHash -Algorithm SHA256`. Stop on a mismatch.
2. Close the game normally before the first launch. If the owner has a session open, let them save and exit first. Keep Steam open.
3. Choose either the 1.13.0 setup program or the ZIP. For a portable copy, extract the entire ZIP into a new writable folder outside Steam. Allow about 3 GiB per copy plus temporary space. Use **Play Cash Run.cmd** in that extracted folder. Do not run it from an archive preview.
4. Select the existing Standard Procedures game directory if prompted. No replacement Steam files, Workshop subscription, other game or separate mod loader is required. The launcher prepares its private game copy and wardrobe.
5. Check for **13 MAPS** on the title screen, open a private offline lobby and select Gun Game. Phil's Tower, Phil's Saloon, Phil's House, Professional, Train Heist and Phil's Gas should be the first six rows. Everyone playing together needs protocol `1.0.7-cr13maps1130`.

If a file is missing, extract a fresh copy and check the supplied hash again. Never copy files into the Steam folder. To remove this version, delete only its individual mod folder and its specific shortcut when the game has closed. The separate Workshop profile keeps the player's settings.
