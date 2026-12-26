# Install the 1.14.2 Workshop edition

For an update from 1.14.0, open the existing launcher and choose **Update** with the owner’s approval. The host and all players need the same release.

## Install with the launcher

1. Confirm the owner wants a download and installation. Check that the Windows Steam game is Standard Procedures 1.0.8, build 27664263. Leave Steam running. Let the player finish any active game and exit normally.
2. Use the [official pack release](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/tag/v1.14.2). Get **Cash-Run-Launcher.exe** and **SHA256SUMS.txt**. Compare the launcher's SHA-256 with its entry using PowerShell `Get-FileHash -Algorithm SHA256`. Stop on a mismatch. No GitHub login is required.
3. Open the launcher and use **Play**. Locate `Standard_Procedures.exe` in the Steam game folder if needed. For an existing portable installation, use **Find my pack** and select its **Play.exe**. Keep the original installation in place. Standard installations are detected automatically.
4. Check the offered version, destination and size with the owner. Choose **Install** for a new copy or **Update** to reuse matching files. Allow about 3 GiB per version plus the download and temporary space. Leave **Settings → Always update** off unless the owner opts in. The launcher checks a signed index and file hashes before enabling the new copy.
5. Select **Play**. Look for **13 MAPS** above **HOST**. For a local test, open **Host → Offline** and select Gun Game. Phil's Tower, Phil's Saloon, Phil's House, Professional, Train Heist and Phil's Gas should be the first six rows. Everyone playing together needs protocol `1.0.8-cr13maps1142`.

## Manual or offline installation

Verify the selected release asset against its own checksum. For **Cash-Run-Map-Pack-1.14.2.zip**, extract the entire folder outside Steam and run **Play Cash Run.cmd**. For **Cash-Run-Map-Pack-1.14.2-Setup.exe**, choose **Install** and **Play**. The full installer can prepare the game offline. No separate mod loader, Workshop subscription or other game is required.

GitHub's source archive is different from the portable release ZIP and has a different hash. If the owner already has a source ZIP, extract it completely and keep `installer/scenes` intact. Play.exe can restore Gas, House, Tower and Saloon from verified recovery files.

## Recovery

For a 1.13.0 error mentioning `Intruder Maps/Maps/gas/scene.bin`, use the small launcher to update or install into a clean folder. Never merge versions or change the Steam game files. For a damaged destination, close the game and move that version folder aside before retrying. An older update-aware copy can be opened with `Play Cash Run.cmd --current` to skip automatic installation and forwarding. Keep the separate Workshop profile to preserve settings and outfits.
