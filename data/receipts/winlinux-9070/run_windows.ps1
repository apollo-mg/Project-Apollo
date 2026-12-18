# run_windows.ps1 -- the Windows leg (W1) of PREREG_WINLINUX_9070.md.
# Staged by stage_ntfs.sh into <drive>:\apollo-wininf\ together with the models, the text and the release zips.
# Run from an ordinary (non-admin) PowerShell window, with browsers and chat apps closed:
#   powershell -ExecutionPolicy Bypass -File <drive>:\apollo-wininf\run_windows.ps1
# (uses the staged rocm\ folder for the HIP arms by default; -RocmBin <folder> overrides it)
# (-ExecutionPolicy Bypass applies to this one process only; it changes no system setting.)
# Unattended: about 30-40 minutes. Writes everything under results\W1\ as it goes.

param(
  # Folder holding hipblas.dll / rocblas.dll from a ROCm 10.0 install (llama.cpp discussion #27047).
  # Empty = run as shipped: the HIP arms are then expected to fail to load.
  [string]$RocmBin = ''
)
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Leg = 'W1'
$Out = Join-Path $Root "results\$Leg"
if (Test-Path $Out) { throw "$Out already exists; refusing to overwrite a leg" }
New-Item -ItemType Directory -Path $Out | Out-Null
$Utf8 = New-Object System.Text.UTF8Encoding $false

function Utc { (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ') }
function Ev([string]$msg) {
  $line = "{0}`t{1}`n" -f (Utc), $msg
  [IO.File]::AppendAllText((Join-Path $Out 'events.tsv'), $line, $Utf8)
  Write-Host -NoNewline $line
}
function WriteText([string]$name, [string]$text) { [IO.File]::WriteAllText((Join-Path $Out $name), $text, $Utf8) }
function RunTool([string]$exe, [string]$argstr, [string]$stdout, [string]$stderr) {
  $p = Start-Process -FilePath $exe -ArgumentList $argstr -WorkingDirectory (Split-Path $exe) `
       -RedirectStandardOutput $stdout -RedirectStandardError $stderr -NoNewWindow -Wait -PassThru
  return $p.ExitCode
}

$Models = [ordered]@{
  'M1' = (Join-Path $Root 'models\gemma-4-12b-it-Q4_K_M.gguf')
  'M2' = (Join-Path $Root 'models\gpt-oss-20b-UD-Q6_K_XL.gguf')
}
$Text = Join-Path $Root 'data\wiki.test.raw'
$Zips = @{
  'vk'  = (Join-Path $Root 'zips\llama-b13368-bin-win-vulkan-x64.zip')
  'hip' = (Join-Path $Root 'zips\llama-b13368-bin-win-rocm-10.0-x64.zip')
}
$DevRe  = @{ 'vk' = 'Vulkan\d+'; 'hip' = '(ROCm|HIP)\d+' }
$BackRe = @{ 'vk' = 'Vulkan';    'hip' = 'ROCm|HIP' }

Ev "leg start $Leg"

# ---------- environment record (read-only) ----------
$os = Get-CimInstance Win32_OperatingSystem
$offset = [TimeZoneInfo]::Local.GetUtcOffset((Get-Date)).TotalMinutes
$env_lines = @("leg: $Leg", "utc_start: $(Utc)", "utc_offset_minutes: $offset   (typeperf timestamps are local time)",
               "os: $($os.Caption) $($os.Version) build $($os.BuildNumber)")
foreach ($g in Get-CimInstance Win32_VideoController) {
  $env_lines += "gpu: $($g.Name) | driver $($g.DriverVersion) | driver_date $($g.DriverDate)"
}
$env_lines += "power_plan: $((powercfg /getactivescheme) -join ' ')"
$hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction SilentlyContinue).HwSchMode
$env_lines += "hw_gpu_scheduling_HwSchMode: $hags   (2 = on, 1 = off, empty = default)"
$env_lines += "sleep_states: $((powercfg /a) -join ' | ')"
$sys_hip = Get-ChildItem "$env:SystemRoot\System32\amdhip64*.dll" -ErrorAction SilentlyContinue
$env_lines += "system32_amdhip64: $(($sys_hip | ForEach-Object { $_.Name + ' ' + $_.VersionInfo.FileVersion }) -join ', ')"
$env_lines += "ram_gb: $([math]::Round($os.TotalVisibleMemorySize / 1MB, 1))"
WriteText 'env.txt' (($env_lines -join "`n") + "`n")

# ---------- prerequisites (read-only checks) ----------
$sys32 = "$env:SystemRoot\System32"
$vc = @('MSVCP140.dll', 'VCRUNTIME140.dll', 'VCRUNTIME140_1.dll') | Where-Object { -not (Test-Path (Join-Path $sys32 $_)) }
if ($vc) {
  Ev "ABORT missing Visual C++ runtime: $($vc -join ', '). Install the Microsoft Visual C++ Redistributable (x64, 2015-2022) and rerun."
  throw "missing VC++ runtime"
}
Ev "VC++ runtime present; vulkan-1.dll in System32: $(Test-Path (Join-Path $sys32 'vulkan-1.dll'))"
$onPath = @($env:PATH -split ';' | Where-Object { $_ -and (Test-Path (Join-Path $_ 'hipblas.dll')) })
Ev "hipblas.dll on PATH before the run: $(if ($onPath) { $onPath -join '; ' } else { 'none' })"

# ---------- file identity: every staged file against MANIFEST.sha256 ----------
foreach ($line in Get-Content (Join-Path $Root 'MANIFEST.sha256')) {
  if ($line -notmatch '^([0-9a-f]{64})\s+(.+)$') { continue }
  $want = $Matches[1]; $rel = $Matches[2].Replace('/', '\')
  $got = (Get-FileHash -Algorithm SHA256 -Path (Join-Path $Root $rel)).Hash.ToLower()
  if ($got -ne $want) { Ev "ABORT hash mismatch $rel $got"; throw "hash mismatch: $rel" }
  Ev "hash ok $rel"
}

# ---------- extract the release zips (each into its own folder) ----------
$Bin = @{}
foreach ($b in 'vk', 'hip') {
  $dest = Join-Path $Root "bin\$b"
  if (-not (Test-Path $dest)) { Expand-Archive -Path $Zips[$b] -DestinationPath $dest }
  $Bin[$b] = $dest
}
function FindExe([string]$b, [string]$name) {
  $f = Get-ChildItem -Path $Bin[$b] -Recurse -Filter $name -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($f) { return $f.FullName } else { return $null }
}
$Avail = @{}
foreach ($b in 'vk', 'hip') {
  $exe = FindExe $b 'llama-bench.exe'
  $Avail[$b] = [bool]$exe
  if (-not $exe) { Ev "BACKEND UNAVAILABLE $b : no llama-bench.exe in its zip (its arms will be recorded as failed)"; continue }
  RunTool $exe '--version' (Join-Path $Out "version_$b.txt") (Join-Path $Out "version_$b.err.txt") | Out-Null
  RunTool $exe '--help' (Join-Path $Out "help_bench_$b.txt") (Join-Path $Out "help_bench_$b.err.txt") | Out-Null
  $dlls = Get-ChildItem -Path $Bin[$b] -Recurse -Include 'amdhip64*.dll', 'ggml-*.dll' -ErrorAction SilentlyContinue
  WriteText "dlls_$b.txt" ((($dlls | ForEach-Object { $_.Name + ' ' + $_.VersionInfo.FileVersion }) -join "`n") + "`n")
}

function DevCheck([string]$b, [string]$tag) {
  $exe = FindExe $b 'llama-bench.exe'
  $o = Join-Path $Out "devices_$tag.txt"; $e = Join-Path $Out "devices_$tag.err.txt"
  RunTool $exe '--list-devices' $o $e | Out-Null
  $txt = [string](Get-Content $o -Raw -ErrorAction SilentlyContinue) + [string](Get-Content $e -Raw -ErrorAction SilentlyContinue)
  if ($txt -notmatch '(?m)^\s*(Vulkan\d+|ROCm\d+|HIP\d+):.*9070') {
    $cli = FindExe $b 'llama-cli.exe'
    if ($cli) {
      RunTool $cli '--list-devices' $o $e | Out-Null
      $txt = [string](Get-Content $o -Raw -ErrorAction SilentlyContinue) + [string](Get-Content $e -Raw -ErrorAction SilentlyContinue)
    }
  }
  $m = [regex]::Match($txt, '(?m)^\s*(' + $DevRe[$b] + '):.*9070')
  if ($m.Success) { return $m.Groups[1].Value } else { return $null }
}
function AssertRows([string]$jsonl, [string]$b) {
  $rows = @(Get-Content $jsonl | Where-Object { $_.Trim().StartsWith('{') } | ForEach-Object { $_ | ConvertFrom-Json })
  $bad = @($rows | Where-Object { ("$($_.gpu_info)" -notmatch '9070') -or ("$($_.backends)" -notmatch $BackRe[$b]) })
  Ev "  $($rows.Count) rows, $($bad.Count) failing the device assert"
  return ($rows.Count -gt 0 -and $bad.Count -eq 0)
}

# ---------- HIP as shipped, then with the ROCm libraries (this process only; no system change) ----------
if ($Avail['hip']) {
  $d0 = DevCheck 'hip' 'hip_as_shipped'
  Ev "HIP as shipped (no ROCm on PATH added): $(if ($d0) { 'device ' + $d0 } else { 'no device: backend did not load' })"
}
$defaultRocm = Join-Path $Root 'rocm\_rocm_sdk_libraries\bin'
if (-not $RocmBin -and (Test-Path (Join-Path $defaultRocm 'hipblas.dll'))) { $RocmBin = $defaultRocm }
if ($RocmBin) {
  if (-not (Test-Path (Join-Path $RocmBin 'hipblas.dll'))) { Ev "ABORT -RocmBin has no hipblas.dll: $RocmBin"; throw "bad RocmBin" }
  $env:PATH = "$RocmBin;$env:PATH"
  $vers = Get-ChildItem $RocmBin -Include 'hipblas*.dll', 'rocblas*.dll', 'amdhip64*.dll' -Recurse -ErrorAction SilentlyContinue |
          ForEach-Object { $_.Name + ' ' + $_.VersionInfo.FileVersion }
  Ev "RocmBin added to this process's PATH: $RocmBin | $($vers -join ', ')"
  # Diagnostic only (not data): one short HIP run with AMD's kernel-pack loader logging, so a failure to find
  # ../.kpack/blas_lib_gfx1201.kpack is visible in hip_kpack_probe.log.
  if ($Avail['hip']) {
    $d1 = DevCheck 'hip' 'hip_with_rocm'
    Ev "HIP with ROCm libraries: $(if ($d1) { 'device ' + $d1 } else { 'no device: backend did not load' })"
    if ($d1) {
      $env:ROCM_KPACK_DEBUG = '1'
      $a = '-m "' + $Models['M1'] + '" -dev ' + $d1 + ' -ngl 99 -fa 1 -p 512 -n 0 -r 1 -o jsonl'
      $rc = RunTool (FindExe 'hip' 'llama-bench.exe') $a (Join-Path $Out 'hip_kpack_probe.jsonl') (Join-Path $Out 'hip_kpack_probe.log')
      Remove-Item Env:ROCM_KPACK_DEBUG
      Ev "kpack probe rc=$rc ($((Select-String -Path (Join-Path $Out 'hip_kpack_probe.log') -Pattern 'kpack:' -ErrorAction SilentlyContinue | Measure-Object).Count) kpack log lines)"
    }
  }
}

# ---------- GPU memory sampler (1 Hz): catches WDDM spill into shared memory ----------
$tpCsv = Join-Path $Out 'gpumem_1hz.csv'
$tpArgs = '"\GPU Adapter Memory(*)\Dedicated Usage" "\GPU Adapter Memory(*)\Shared Usage" -si 1 -f CSV -y -o "' + $tpCsv + '"'
$tp = Start-Process -FilePath 'typeperf.exe' -ArgumentList $tpArgs -WindowStyle Hidden -PassThru
WriteText 'typeperf.pid' "$($tp.Id)`n"

try {
  # ---------- bench passes: VK, HIP, VK, HIP per model ----------
  foreach ($m in $Models.Keys) {
    foreach ($pass in 1, 2) {
      foreach ($b in 'vk', 'hip') {
        $tag = "${m}_${b}_p$pass"
        try {
          if (-not $Avail[$b]) { Ev "ARM FAIL $tag backend unavailable"; continue }
          $dev = DevCheck $b $tag
          if (-not $dev) { Ev "ARM FAIL $tag device check (see devices_$tag.txt)"; continue }
          Ev "arm start $tag dev=$dev"
          $exe = FindExe $b 'llama-bench.exe'
          $a = '-m "' + $Models[$m] + '" -dev ' + $dev + ' -ngl 99 -fa 1 -p 512 -n 128 -d 0,8192 -r 5 -o jsonl'
          $rc = RunTool $exe $a (Join-Path $Out "bench_$tag.jsonl") (Join-Path $Out "bench_$tag.log")
          if ($null -eq $rc) { Ev "  rc=unknown (PowerShell returned no exit code); judging by the rows" }
          elseif ($rc -ne 0) { Ev "ARM FAIL $tag rc=$rc"; continue }
          if (AssertRows (Join-Path $Out "bench_$tag.jsonl") $b) { Ev "arm end $tag ok" } else { Ev "ARM FAIL $tag device assert" }
        } catch { Ev "ARM FAIL $tag exception $($_.Exception.Message)" }
      }
    }
  }
  # ---------- perplexity, one per model x backend ----------
  foreach ($m in $Models.Keys) {
    foreach ($b in 'vk', 'hip') {
      $tag = "${m}_${b}_ppl"
      try {
        if (-not $Avail[$b]) { Ev "ARM FAIL $tag backend unavailable"; continue }
        $dev = DevCheck $b $tag
        if (-not $dev) { Ev "ARM FAIL $tag device check"; continue }
        $exe = FindExe $b 'llama-perplexity.exe'
        if (-not $exe) { Ev "ARM FAIL $tag no llama-perplexity.exe"; continue }
        Ev "arm start $tag dev=$dev"
        $a = '-m "' + $Models[$m] + '" -dev ' + $dev + ' -ngl 99 -fa on -c 512 --chunks 40 -f "' + $Text + '"'
        $rc = RunTool $exe $a (Join-Path $Out "ppl_$tag.out.txt") (Join-Path $Out "ppl_$tag.log")
        $ppl = Select-String -Path (Join-Path $Out "ppl_$tag.log"), (Join-Path $Out "ppl_$tag.out.txt") -Pattern 'Final estimate: PPL = [0-9.]+' |
               Select-Object -Last 1
        Ev "arm end $tag rc=$rc $(if ($ppl) { $ppl.Matches[0].Value })"
      } catch { Ev "ARM FAIL $tag exception $($_.Exception.Message)" }
    }
  }
  Ev "leg done $Leg"
} finally {
  Stop-Process -Id $tp.Id -ErrorAction SilentlyContinue
  Ev "leg end"
}
Write-Host ""
Write-Host "Done. Results are in $Out"
Write-Host "Next: Shut down Windows (Start > Power > Shut down) and boot back into Linux."
