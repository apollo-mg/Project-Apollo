# Handoff: the Windows leg of PREREG_WINLINUX_9070.md

For Mark, and for a Claude Code session on Windows if one is used. The design and its rules are in
`PREREG_WINLINUX_9070.md` (in the Apollo repo, `data/receipts/winlinux-9070/`). Do not change the design on Windows:
the point is that both systems run the same thing.

## Once, before the first run

In Windows, in an **admin** PowerShell:

```
powercfg /h off
```

This turns off hibernation and Fast Startup with it. Without it, Linux sees the NTFS drives as hibernated and
cannot write the test files to them. Then shut Windows down fully (Start > Power > Shut down).

Also check that the Microsoft Visual C++ Redistributable (x64, 2015-2022) is installed (Settings > Apps, search
"Visual C++"). Every llama.cpp Windows binary needs it and none of the zips include it. If it is missing, install
it from Microsoft's site. The script checks for it and stops with this message if it is absent.

## Order on the day

1. Linux: close Chrome and Discord. Claude runs leg L1 (~30-40 min).
2. Linux: the files are already staged on the "Games 2TB" drive in `apollo-wininf\` (models, text, release zips,
   AMD's ROCm 10.0 libraries in `rocm\`, `run_windows.ps1`, `MANIFEST.sha256`). Nothing needs installing on Windows
   for ROCm: the script points itself at `rocm\` (after first recording that HIP does not load without it).
3. Reboot, F11, pick the Windows disk.
4. Windows: open Adrenalin, note its version, and check Performance > Tuning is at defaults (a photo or screenshot
   is enough). Close browsers, chat apps and game launchers. Let Windows Update finish if it is busy.
5. Windows: open an ordinary (not admin) PowerShell and run, with the Games drive's letter in place of `G:`:

   ```
   powershell -ExecutionPolicy Bypass -File G:\apollo-wininf\run_windows.ps1
   ```

   `-ExecutionPolicy Bypass` applies to this one process only. The script first re-hashes every staged file
   (a few minutes for 19 GB on the HDD), then runs unattended for about 30-40 minutes. Leave the PC alone meanwhile.
6. When it prints "Done", shut Windows down (not hibernate), boot Linux, and tell Claude you are back.
   Claude runs leg L2, copies `apollo-wininf\results\W1\` into `raw/W1/`, and analyzes.

## If something fails

The script records a failed arm (for example, the ROCm build cannot find a HIP runtime) and carries on with the
rest. **A failed arm is a result, not something to fix mid-leg.** Do not install the HIP SDK, a different driver or
another tool during the leg; a follow-up can test that separately, with Mark's OK.

If it aborts outright (a hash mismatch), nothing was measured: note the message and boot back to Linux.

## Rules for a Claude Code session on Windows

- Before Mark runs the script, check that it parses (this does not edit it):
  `$e=$null; [System.Management.Automation.Language.Parser]::ParseFile('G:\apollo-wininf\run_windows.ps1',[ref]$null,[ref]$e) | Out-Null; $e`
  Empty output means it parses. Any error: stop and tell Mark; do not fix it on Windows.
- Read `run_windows.ps1`, the results and the logs; explain failures. Do not edit the script or rerun a leg:
  `results\W1` must come from one unattended run.
- Write only under `apollo-wininf\`. No installs, no settings changes, no git pushes, no posts.
- Results return through the Games drive, so Windows needs no GitHub login.
