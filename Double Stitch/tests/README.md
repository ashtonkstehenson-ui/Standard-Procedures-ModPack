# Double Stitch offline checks

Use the source package, a writable folder outside Steam and your own installed Windows game. Run the following commands from the package root in PowerShell. Close any running Double Stitch game first.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 catalog
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 round -Extra 1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 round -Extra 2
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 grid -Extra 1
```

The first command runs the real clothing selectors, swatches and presets. It replaces the test outfit and catalog in `%APPDATA%\Godot\app_userdata\SP Double Stitch Lab`. The two round checks load that saved outfit in separate offline Street Freeplay matches, first Zelenomash and then SMOG. Each checks the active meshes, materials, camera visibility and gas mask. The grid check also searches the standalone Freeplay menu for the RPK-74 and SAIGA, checks their icons and spawns each weapon and a spare magazine. All four runs use the headless renderer. A round check does not establish internet multiplayer compatibility.

The verifier invokes `Launch.ps1 -PrepareOnly`, which validates the installed game and refreshes the player cache's reference to this source folder. It copies the five verified files to `Lab\Verify-27664263`. Only this separate copy loads the tests. To use another Steam library, append `-GameDir "D:\Steam\steamapps\common\Standard Procedures"` with the correct location. The player cache and test copy each use about 405 MiB, plus any captures.

## Accessory hits and saved outfits

Run the following from the Double Stitch source directory. Keep the two linked-outfit runs in order. These tests use dedicated Hits and Linked lab profiles.

```powershell
.\tests\Verify.ps1 hits -Extra 1
.\tests\Verify.ps1 hits -Extra 2
.\tests\Verify.ps1 projectile -Extra 1
.\tests\Verify.ps1 projectile -Extra 2
.\tests\Verify.ps1 linked
.\tests\Verify.ps1 linked -Extra reload
```

The ray test compares all accessories against the original head after spawn protection expires. The headless projectile test fires through Catch of the Day or Duck Patrol, then checks a direct hit. The linked tests check color changes, switching teams, Apply Changes and restoring the saved outfit. For Incognito close-ups run `tests\Verify.ps1 fit -Extra '0 1 incognito'`.

## Rendered checks

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 fit
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 look
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1 preview
```

These checks automatically use a windowed renderer with dummy audio. The default resolution is 1600 by 900. The `fit` test saves both factions' full pose sets under `Lab\Verify-27664263\fit`. It uses zero-based team arguments, unlike the round tests. Use `-Extra '0 head'` for Zelenomash close-ups, `-Extra '1 body'` for SMOG body and weapon shots or `-Extra '0 spin'` for the Whirlybird set. The `look` test saves a smaller selection of outfit and interface PNGs in the test directory. The `preview` test writes silent JPEG frames to its `capture` subfolder. Each render overwrites the corresponding lab captures.

To rebuild the optional HTML viewer after a successful catalog and a complete fit pass, run this command from the source root with Python 3. The generator uses the standard library and writes `Release\Fit Review\index.html`.

```powershell
python -B -c "from tools import gallery as g; g.PHOTOS = g.ROOT / 'Lab/Verify-27664263/fit'; g.main()"
```

## Results

Each process reports its exit code and writes separate logs in `Lab\Verify-27664263\logs`. Success requires a completion marker and a clean process exit. The verifier reports known Godot dummy-renderer diagnostics separately and retains them in the logs. Script errors, failed checks, missing captures or other engine errors fail the test. Use `-Render` on the catalog test to cross-check the headless result with graphics enabled. A slower computer may need `-TimeoutSeconds 600` or `-Frames 24000`.

Keep the lab private. It contains a copy of your game and logs that may include local account details. To play again from a different extracted folder, run its normal launcher.
