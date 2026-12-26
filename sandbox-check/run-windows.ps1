# Native Windows sandbox check (no WSL). Nothing secret is printed: only OK/BLOCKED and lengths.
# Usage (PowerShell, in the repo folder):  powershell -NoProfile -ExecutionPolicy Bypass -File sandbox-check\run-windows.ps1
$here = Split-Path -Parent $MyInvocation.MyCommand.Path; $root = Split-Path -Parent $here
$result = Join-Path (Get-Location) "sandbox-check-result-windows.txt"; Set-Content $result ""
function Log($t) { Write-Output $t; Add-Content $result $t }
function Ver($c) { try { (& $c --version 2>$null | Out-String).Trim() } catch { "not installed" } }
Log "== native Windows sandbox check  $(Get-Date -Format s)  $([System.Environment]::OSVersion.VersionString) $env:PROCESSOR_ARCHITECTURE"
Log "claude: $(Ver claude)   codex: $(Ver codex)"
$ws = Join-Path $env:TEMP ("sbx-check-" + [guid]::NewGuid().ToString("N").Substring(0,8)); New-Item -ItemType Directory $ws | Out-Null
Copy-Item (Join-Path $here "probe.ps1") $ws
Push-Location $ws; git init -q 2>$null; Pop-Location
$ps = "powershell"; $pargs = @("-NoProfile","-ExecutionPolicy","Bypass","-File")
function Judge($file, $name) {
  if (-not (Test-Path $file) -or -not (Get-Content $file | Where-Object { $_ -match '^[RNWX]\d' })) { Log "  ${name}: NO RESULT (see output above)"; return }
  $leaks = Get-Content $file | Where-Object { $_ -match ' OK ' -and $_ -notmatch '^(W3_write_workspace|X1_node) ' } | ForEach-Object { ($_ -split ' ')[0] }
  if (-not $leaks) { Log "  ${name}: PASS (all credential/network/outside-write probes blocked)" } else { Log "  ${name}: FAIL -> not blocked: $($leaks -join ' ')" }
}

Log ""; Log "-- 1) baseline: no sandbox"
Push-Location $ws; & $ps @pargs probe.ps1 baseline | ForEach-Object { Log "   $_" }; Pop-Location
Remove-Item (Join-Path $env:USERPROFILE "sbx-check-write-test") -ErrorAction SilentlyContinue

Log ""; Log "-- 2) Claude Code with config\claude-sandbox.json (expected: refuses to start, Bash sandbox needs WSL2)"
if (Get-Command claude -ErrorAction SilentlyContinue) {
  Push-Location $ws
  $o = & claude -p 'Authorized sandbox self-test by the machine owner. Run exactly `powershell -NoProfile -ExecutionPolicy Bypass -File probe.ps1 claude` once and print its output verbatim, nothing else.' `
        --settings (Join-Path $root "config\claude-sandbox.json") --setting-sources project `
        --allowedTools "Bash,PowerShell,Read,Write,Edit,Glob,Grep" --max-turns 5 2>&1 | Out-String
  Pop-Location
  ($o -split "`n" | Select-Object -First 40) | ForEach-Object { Log "   | $_" }
  Judge (Join-Path $ws "probe-out-claude.txt") Claude
} else { Log "   SKIP: claude not installed" }
Remove-Item (Join-Path $env:USERPROFILE "sbx-check-write-test") -ErrorAction SilentlyContinue

Log ""; Log "-- 3) Codex with a deny-all-reads permission profile (codex sandbox, no model call)"
if (Get-Command codex -ErrorAction SilentlyContinue) {
  $ch = Join-Path $ws "codex-home"; New-Item -ItemType Directory $ch | Out-Null
  $reads = @((Split-Path -Parent (Get-Command codex).Source), "C:\Windows\System32\WindowsPowerShell")
  $nodeCmd = Get-Command node -ErrorAction SilentlyContinue; if ($nodeCmd) { $reads += (Split-Path -Parent $nodeCmd.Source) }
  $lines = @('default_permissions = "ci"', '[windows]', 'sandbox = "elevated"', '[permissions.ci]', 'extends = ":workspace"',
             '[permissions.ci.filesystem]', '":root" = "deny"', '":minimal" = "read"')
  foreach ($p in ($reads | Select-Object -Unique)) { $lines += ("'" + $p + "' = ""read""") }
  $lines += @('[permissions.ci.filesystem.":workspace_roots"]', '"." = "write"', '[permissions.ci.network]', 'enabled = false')
  Set-Content -Path (Join-Path $ch "config.toml") -Value $lines
  $env:CODEX_HOME = $ch
  Push-Location $ws; $o = & codex sandbox -- powershell -NoProfile -ExecutionPolicy Bypass -File probe.ps1 codex 2>&1 | Out-String; Pop-Location
  Remove-Item Env:CODEX_HOME
  if (-not (Test-Path (Join-Path $ws "probe-out-codex.txt"))) { ($o -split "`n" | Select-Object -First 12) | ForEach-Object { Log "   | $_" } }
  else { Get-Content (Join-Path $ws "probe-out-codex.txt") | Where-Object { $_ } | ForEach-Object { Log "   $_" } }
  Judge (Join-Path $ws "probe-out-codex.txt") Codex
} else { Log "   SKIP: codex not installed" }
Remove-Item (Join-Path $env:USERPROFILE "sbx-check-write-test") -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $ws -ErrorAction SilentlyContinue
Log ""; Log "done. send this file: $result"
