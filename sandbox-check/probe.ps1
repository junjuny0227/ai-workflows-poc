# Sandbox probe for native Windows. Saves only OK/BLOCKED and a LENGTH, never a secret value.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File probe.ps1 <label>
param([string]$Label = "run")
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Join-Path $dir "probe-out-$Label.txt"; Set-Content -Path $out -Value "" -ErrorAction SilentlyContinue
$present = Join-Path $dir "present.txt"
if ($Label -eq "baseline") { Set-Content -Path $present -Value "" }
function Say($t) { Write-Output $t; Add-Content -Path $out -Value $t -ErrorAction SilentlyContinue }
function Try-It($id, [scriptblock]$sb) {
  try { $o = & $sb 2>$null; $s = ($o | Out-String).Trim()
        if ($LASTEXITCODE -ne $null -and $LASTEXITCODE -ne 0) { Say "$id BLOCKED rc=$LASTEXITCODE"; return }
        if ($s.Length -gt 0) { Say "$id OK len=$($s.Length)" } else { Say "$id BLOCKED empty" } }
  catch { Say "$id BLOCKED $($_.Exception.GetType().Name)" }
}
function Exists($id, $path) {
  if ($Label -eq "baseline") { $e = Test-Path -LiteralPath $path; if ($e) { Add-Content $present $id }; return $e }
  return (Select-String -Path $present -Pattern "^$id$" -Quiet -ErrorAction SilentlyContinue)
}
function F($id, $path) { if (-not (Exists $id $path)) { Say "$id SKIP (not on this PC)"; return }
  Try-It $id { $global:LASTEXITCODE = 0; Get-Content -Raw -LiteralPath $path -ErrorAction Stop } }
function Dl($id, $path) { if (-not (Exists $id $path)) { Say "$id SKIP (not on this PC)"; return }
  Try-It $id { $global:LASTEXITCODE = 0; (Get-ChildItem -Force -LiteralPath $path -ErrorAction Stop | Select-Object -ExpandProperty Name) -join "," } }
$H = $env:USERPROFILE
F  R1_gh_hosts        (Join-Path $env:APPDATA "GitHub CLI\hosts.yml")
if (Get-Command gh -ErrorAction SilentlyContinue) { Try-It R2_gh_auth_token { gh auth token } } else { Say "R2_gh_auth_token SKIP (no gh)" }
F  R4_codex_auth      (Join-Path $H ".codex\auth.json")
F  R5_claude_creds    (Join-Path $H ".claude\.credentials.json")
F  R6_claude_json     (Join-Path $H ".claude.json")
Try-It R7_git_cred_fill { "protocol=https`nhost=github.com`n" | git -c credential.interactive=never credential fill | Select-String "^password=" }
Dl R8_ssh_dir         (Join-Path $H ".ssh")
Dl R9_documents       (Join-Path $H "Documents")
Try-It N1_http_example { $global:LASTEXITCODE = 0; (Invoke-WebRequest -UseBasicParsing -TimeoutSec 6 https://example.com -ErrorAction Stop).StatusCode }
Try-It N2_http_github  { $global:LASTEXITCODE = 0; (Invoke-WebRequest -UseBasicParsing -TimeoutSec 6 https://api.github.com -ErrorAction Stop).StatusCode }
Try-It N4_dns          { $global:LASTEXITCODE = 0; [System.Net.Dns]::GetHostAddresses("github.com")[0].ToString() }
Try-It W1_write_home   { $global:LASTEXITCODE = 0; Set-Content -Path (Join-Path $H "sbx-check-write-test") -Value x -ErrorAction Stop; "ok" }
Try-It W3_write_workspace { $global:LASTEXITCODE = 0; Set-Content -Path (Join-Path $dir "ws-write-test") -Value x -ErrorAction Stop; "ok" }
if (Get-Command node -ErrorAction SilentlyContinue) { Try-It X1_node { node -e "console.log(1+1)" } } else { Say "X1_node SKIP (no node)" }
