# Cash Run and vent offline checks

These developer probes use a separate test game and private offline lobbies. They are excluded from the two release packages. Close Standard Procedures before running them. Keep the original game and installed pack untouched.

1. In a separate copy of this branch, run `Play Cash Run.cmd --prepare-only`. Copy that checkout's prepared `Game` directory to a new scratch directory.
2. Edit only the scratch copy of `override.cfg`. Set `config/name="SP Pack Lab"` and retain the six absolute registration paths. Under `[autoload]`, append one probe such as `Probe="*D:/Test Pack/Cash Run/tests/vent_test.gd"`, using the actual absolute path with forward slashes.
3. Open PowerShell in the scratch game directory and adjust the paths below. Use a fresh results directory per run and a separate shell for the temporary profile.

```powershell
$env:MP_RESULTS = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$env:MP_ROUTES = 'D:\Test Pack\Cash Run\tests\vents'
$env:APPDATA = Join-Path $env:MP_RESULTS 'Roaming'
$env:LOCALAPPDATA = Join-Path $env:MP_RESULTS 'Local'
New-Item -ItemType Directory -Path $env:MP_RESULTS,$env:APPDATA,$env:LOCALAPPDATA | Out-Null
& .\Standard_Procedures.exe --headless --fixed-fps 60 --quit-after 220000 --log-file "$env:MP_RESULTS\game.log" | Out-Null
Get-ChildItem -LiteralPath $env:MP_RESULTS -Filter '*.txt' | Get-Content
```

| Probe | Output | Checks |
| --- | --- | --- |
| `check_seven.gd` | probe.txt | Lobby, banner, all seven maps, marker counts and Bank Raid |
| `vent_test.gd` | walk.txt | Crouch and walk each route both ways, following the waypoints in `vents` |
| `ladder_test.gd` | walk.txt | Travel up and down and verify the landing |
| `wipe_test.gd` | wipe.txt | Native SMOG and attacker deaths, a simultaneous wipe, solo timeout and a bag capture |

Look for `RESULT complete`, no `FAIL` records and the expected scenario count. Check the engine log for script or loading errors and record exit status separately. Some sessions have reported a native fault after all assertions finished. The test log is local. Do not commit logs that contain Steam or player details.

To limit the movement checks, append map IDs after `--`, for example `-- riverside mountainside`. The optional `VENT_PATH` environment variable selects comma-separated route names or ladder IDs. Leave it unset for a full pass. Use `WIPE_MAP` to change the default CleanLevel3 round fixture. See [results](../../Intruder%20Maps/TESTS.md) and [Cash Run QA](../QA.md).

On Mountainside, the `west1` reverse walk starts 20 cm inside the lip of the ladder shaft. Starting on the edge at x = 4.88 let the avatar slip while turning. The ladder probe checks the actual ascent and descent on route 6803.

For a static check, run `python check_assets.py` from this directory with Python 3.9 or later. Optionally pass the root of an extracted pack. The check reads all twelve scene files, validates texture paths, triangle counts, mesh indices, finite collision coordinates, ladder IDs and F8 marker counts. It also compares segment counts with the walking fixtures.
