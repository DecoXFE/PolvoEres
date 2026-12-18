# Developer tooling for the MiJuego Godot project.
# Usage: .\dev.cmd <command> [options]      (or: powershell -File tools\dev.ps1 <command> ...)
# Keep this file ASCII-only (Windows PowerShell 5.1 reads BOM-less files as ANSI).

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Root      = Split-Path -Parent $PSScriptRoot
$GameDir   = Join-Path $Root 'game'
$EngineDir = Join-Path $Root 'engine'
$GodotVersion = '4.8-stable'
$GodotGui     = Join-Path $EngineDir "Godot_v$GodotVersion`_win64.exe"
$GodotConsole = Join-Path $EngineDir "Godot_v$GodotVersion`_win64_console.exe"
$ReleaseBase  = "https://github.com/godotengine/godot/releases/download/$GodotVersion"
$EditorZip    = "Godot_v$GodotVersion`_win64.exe.zip"
$TemplatesTpz = "Godot_v$GodotVersion`_export_templates.tpz"
$Sha512 = @{
  $EditorZip    = '77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a'
  $TemplatesTpz = '1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307'
}
$GameName = 'PolvoEres'

$Command = if ($args.Count -gt 0) { [string]$args[0] } else { 'help' }
$Rest = @()
if ($args.Count -gt 1) { $Rest = @($args[1..($args.Count - 1)] | ForEach-Object { [string]$_ }) }

# ---------------------------------------------------------------- helpers
function Write-Step([string]$msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)   { Write-Host "OK  $msg" -ForegroundColor Green }
function Write-Bad([string]$msg)  { Write-Host "ERR $msg" -ForegroundColor Red }

function Get-Opt([string]$name, $default = $null) {
  # Accepts --name=value, --name value, -name value
  for ($i = 0; $i -lt $script:Rest.Count; $i++) {
    $a = $script:Rest[$i]
    if ($a -match "^--?$([regex]::Escape($name))=(.*)$") { return $Matches[1] }
    if ($a -match "^--?$([regex]::Escape($name))$") {
      if ($i + 1 -lt $script:Rest.Count) { return $script:Rest[$i + 1] }
      return $true
    }
  }
  return $default
}
function Get-AllOpt([string]$name) {
  $vals = @()
  foreach ($a in $script:Rest) { if ($a -match "^--?$([regex]::Escape($name))=(.*)$") { $vals += $Matches[1] } }
  return ,$vals
}
function Get-Positional {
  $out = @(); $skip = $false
  for ($i = 0; $i -lt $script:Rest.Count; $i++) {
    $a = $script:Rest[$i]
    if ($skip) { $skip = $false; continue }
    if ($a -match '^--?[A-Za-z]') {
      if ($a -notmatch '=' -and $i + 1 -lt $script:Rest.Count -and $script:Rest[$i + 1] -notmatch '^--?[A-Za-z]') { $skip = $true }
      continue
    }
    $out += $a
  }
  return ,$out
}

function Quote-Arg([string]$s) {
  if ($s -eq '') { return '""' }
  if ($s -notmatch '[\s"]') { return $s }
  return '"' + ($s -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Assert-Engine {
  if (-not (Test-Path $GodotConsole)) { throw "Godot not found in engine/. Run: .\dev.cmd setup" }
}

# Serialize all Godot runs that touch the project (parallel agents share one checkout).
function Invoke-Locked([scriptblock]$body) {
  $m = New-Object System.Threading.Mutex($false, 'Global\MiJuegoGodotLock')
  $got = $false
  try {
    try { $got = $m.WaitOne([TimeSpan]::FromMinutes(15)) } catch [System.Threading.AbandonedMutexException] { $got = $true }
    if (-not $got) { throw 'Timed out waiting for the Godot lock (another Godot run is busy).' }
    & $body
  } finally {
    if ($got) { $m.ReleaseMutex() }
    $m.Dispose()
  }
}

function Strip-Ansi([string]$s) { return ($s -replace ([string][char]27 + '\[[0-9;?]*[A-Za-z]'), '') }

# Runs the console Godot binary, returns @{ Code; Lines }
function Invoke-Godot([string[]]$GodotArgs, [int]$TimeoutSec = 600, [switch]$Quiet) {
  Assert-Engine
  $argLine = ($GodotArgs | ForEach-Object { Quote-Arg $_ }) -join ' '
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $env:ComSpec
  $psi.Arguments = '/d /s /c "' + (Quote-Arg $GodotConsole) + ' ' + $argLine + ' 2>&1"'
  $psi.WorkingDirectory = $Root
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    try { & taskkill.exe /T /F /PID $p.Id | Out-Null } catch {}
    Write-Bad "Godot timed out after $TimeoutSec s and was killed."
    $code = 124
  } else { $p.WaitForExit(); $code = $p.ExitCode }
  $text = Strip-Ansi ($outTask.Result + $errTask.Result)
  $lines = @($text -split "`r?`n")
  if (-not $Quiet) { $lines | Where-Object { $_ -ne '' } | ForEach-Object { Write-Host $_ } }
  return @{ Code = $code; Lines = $lines }
}

$BenignPatterns = @(
  'Unicode parsing error',
  'ObjectDB instances leaked at exit',
  'resources still in use at exit',
  'RID allocations of type',
  'Pages in use exist at exit'
)
function Get-ErrorLines([string[]]$lines, [string[]]$onlyPrefixes = @()) {
  $errs = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*(SCRIPT ERROR|ERROR|USER ERROR|USER SCRIPT ERROR):' -or $l -match 'Parse Error:' -or $l -match '^\s*\[validate\] FAIL') {
      $benign = $false
      foreach ($b in $BenignPatterns) { if ($l -like "*$b*") { $benign = $true } }
      if ($benign) { continue }
      $ctx = $l
      if ($i + 1 -lt $lines.Count -and $lines[$i + 1] -match '^\s+at:') { $ctx = "$l`n$($lines[$i + 1])" }
      if ($onlyPrefixes.Count -gt 0) {
        $hit = $false
        foreach ($pfx in $onlyPrefixes) { if ($ctx -like "*$pfx*") { $hit = $true } }
        if (-not $hit) { continue }
      }
      $errs += $ctx
    }
  }
  return ,$errs
}

function Normalize-Res([string]$p) {
  if ($p -like 'res://*') { return $p }
  $p = $p -replace '\\', '/'
  $p = $p -replace '^\./', ''
  $p = $p -replace '^game/', ''
  return "res://$p"
}

# ---------------------------------------------------------------- commands
function Cmd-Setup {
  New-Item -ItemType Directory -Force -Path (Join-Path $EngineDir 'downloads') | Out-Null
  if (-not (Test-Path $GodotConsole)) {
    Write-Step "Downloading Godot $GodotVersion"
    $zip = Join-Path $EngineDir "downloads\$EditorZip"
    & curl.exe -L --fail --retry 3 -sS -o $zip "$ReleaseBase/$EditorZip"
    if ((Get-FileHash $zip -Algorithm SHA512).Hash.ToLower() -ne $Sha512[$EditorZip]) { throw 'Checksum mismatch (editor)' }
    & tar.exe -xf $zip -C $EngineDir
    Remove-Item $zip -Force
  }
  Set-Content -Path (Join-Path $EngineDir '_sc_') -Value '' -Encoding Ascii
  $tplDir = Join-Path $EngineDir ('editor_data\export_templates\' + ($GodotVersion -replace '-', '.'))
  if (-not (Test-Path (Join-Path $tplDir 'windows_release_x86_64.exe'))) {
    Write-Step 'Downloading export templates (~1.3 GB)'
    $tpz = Join-Path $EngineDir "downloads\$TemplatesTpz"
    & curl.exe -L --fail --retry 3 -sS -o $tpz "$ReleaseBase/$TemplatesTpz"
    if ((Get-FileHash $tpz -Algorithm SHA512).Hash.ToLower() -ne $Sha512[$TemplatesTpz]) { throw 'Checksum mismatch (templates)' }
    $x = Join-Path $EngineDir 'downloads\tpz'
    New-Item -ItemType Directory -Force -Path $x | Out-Null
    & tar.exe -xf $tpz -C $x
    New-Item -ItemType Directory -Force -Path $tplDir | Out-Null
    Get-ChildItem (Join-Path $x 'templates') | Move-Item -Destination $tplDir -Force
    Remove-Item $x, $tpz -Recurse -Force
  }
  if (-not (Test-Path (Join-Path $EngineDir 'docs\doc\classes\Node.xml'))) { Cmd-Docs }
  Cmd-Import
  Write-Ok 'Setup complete'
}

function Cmd-Docs {
  Write-Step 'Generating local API reference (engine/docs)'
  $docs = Join-Path $EngineDir 'docs'
  New-Item -ItemType Directory -Force -Path $docs | Out-Null
  $r = Invoke-Godot @('--headless', '--doctool', $docs) -Quiet
  Write-Ok "docs exit $($r.Code)"
}

function Cmd-Import {
  Write-Step 'Importing project (headless)'
  $r = Invoke-Locked { Invoke-Godot @('--headless', '--path', $GameDir, '--import') -Quiet -TimeoutSec 900 }
  $errs = Get-ErrorLines $r.Lines
  foreach ($e in $errs) { Write-Bad $e }
  return $r
}

function Cmd-Check {
  $only = @(Get-Positional | ForEach-Object { Normalize-Res $_ })
  $imp = Cmd-Import
  Write-Step 'Validating scripts and scenes'
  $gargs = @('--headless', '--path', $GameDir, '--script', 'res://addons/dev_tools/validate.gd')
  if ($only.Count -gt 0) { $gargs += @('--', "--only=$($only -join ';')") }
  $r = Invoke-Locked { Invoke-Godot $gargs -Quiet -TimeoutSec 600 }
  $prefixes = @(); if ($only.Count -gt 0) { $prefixes = $only }
  $errs = Get-ErrorLines ($imp.Lines + $r.Lines) $prefixes
  $r.Lines | Where-Object { $_ -match '^\[validate\]' } | ForEach-Object { Write-Host $_ }
  if ($errs.Count -gt 0 -or $r.Code -ne 0) {
    foreach ($e in ($errs | Select-Object -Unique)) { Write-Bad $e }
    Write-Bad "check FAILED ($($errs.Count) error lines, validator exit $($r.Code))"
    exit 1
  }
  Write-Ok 'check passed'
}

function Cmd-Test {
  [void](Cmd-Import)
  Write-Step 'Running GUT tests (headless)'
  $gargs = @('--headless', '--path', $GameDir, '-s', 'res://addons/gut/gut_cmdln.gd', '-gexit')
  $sel = Get-Opt 'select'; if ($sel) { $gargs += "-gselect=$sel" }
  $tst = Get-Opt 'test';   if ($tst) { $gargs += "-gunit_test_name=$tst" }
  $r = Invoke-Locked { Invoke-Godot $gargs -TimeoutSec 900 }
  if ($r.Code -ne 0) { Write-Bad "tests FAILED (exit $($r.Code))"; exit 1 }
  Write-Ok 'tests passed'
}

function Cmd-Smoke {
  $pos = Get-Positional
  $frames = [int](Get-Opt 'frames' 600)
  $gargs = @('--headless', '--path', $GameDir, '--fixed-fps', '60', '--quit-after', "$frames")
  if ($pos.Count -gt 0) { $gargs += @('--scene', (Normalize-Res $pos[0])) }
  $userArgs = @()
  foreach ($h in (Get-AllOpt 'hold'))  { $userArgs += "--hold=$h" }
  foreach ($c in (Get-AllOpt 'click')) { $userArgs += "--click=$c" }
  foreach ($c in (Get-AllOpt 'aim'))   { $userArgs += "--aim=$c" }
  if ($userArgs.Count -gt 0) { $gargs += @('--') + $userArgs }
  [void](Cmd-Import)
  Write-Step "Smoke run ($frames frames, headless)"
  $r = Invoke-Locked { Invoke-Godot $gargs -Quiet -TimeoutSec 300 }
  $errs = Get-ErrorLines $r.Lines
  $r.Lines | Where-Object { $_ -match '^\[(DevTools|Game|smoke)\]' } | Select-Object -Last 30 | ForEach-Object { Write-Host $_ }
  if ($errs.Count -gt 0) {
    foreach ($e in ($errs | Select-Object -Unique | Select-Object -First 40)) { Write-Bad $e }
    Write-Bad "smoke FAILED ($($errs.Count) error lines)"; exit 1
  }
  Write-Ok "smoke passed (exit $($r.Code))"
}

function Cmd-Shot {
  $pos = Get-Positional
  $frames = Get-Opt 'frames' '90'
  $frames = ([string]$frames) -replace '[+/; ]', ','
  $name = Get-Opt 'name' 'shot'
  $outDir = Get-Opt 'out' (Join-Path $Root 'shots')
  if (-not [System.IO.Path]::IsPathRooted($outDir)) { $outDir = Join-Path $Root $outDir }
  New-Item -ItemType Directory -Force -Path $outDir | Out-Null
  $gargs = @('--path', $GameDir, '--fixed-fps', '60', '--windowed', '--resolution', (Get-Opt 'res' '1280x720'), '--position', '40,40')
  if ($pos.Count -gt 0) { $gargs += @('--scene', (Normalize-Res $pos[0])) }
  $userArgs = @("--shot-dir=$outDir", "--shot-frames=$frames", "--shot-prefix=$name")
  foreach ($h in (Get-AllOpt 'hold'))  { $userArgs += "--hold=$h" }
  foreach ($c in (Get-AllOpt 'click')) { $userArgs += "--click=$c" }
  foreach ($c in (Get-AllOpt 'aim'))   { $userArgs += "--aim=$c" }
  foreach ($c in (Get-AllOpt 'call'))  { $userArgs += "--call=$c" }
  $gargs += @('--') + $userArgs
  [void](Cmd-Import)
  Write-Step "Screenshots at frames $frames -> $outDir"
  $r = Invoke-Locked { Invoke-Godot $gargs -Quiet -TimeoutSec 180 }
  $shots = @($r.Lines | Where-Object { $_ -match '\[DevTools\] SHOT (.+)$' } | ForEach-Object { ($_ -replace '^.*\[DevTools\] SHOT ', '').Trim() })
  $errs = Get-ErrorLines $r.Lines
  foreach ($e in ($errs | Select-Object -Unique | Select-Object -First 30)) { Write-Bad $e }
  foreach ($s in $shots) { Write-Host "SHOT $s" }
  if ($shots.Count -eq 0) { Write-Bad 'no screenshots were written'; exit 1 }
  if ($errs.Count -gt 0) { Write-Bad "shot finished with $($errs.Count) error lines"; exit 1 }
  Write-Ok "$($shots.Count) screenshot(s)"
}

function Cmd-Run {
  Assert-Engine
  $pos = Get-Positional
  $a = @('--path', (Quote-Arg $GameDir))
  if ($pos.Count -gt 0) { $a += @('--scene', (Normalize-Res $pos[0])) }
  Start-Process -FilePath $GodotGui -ArgumentList ($a -join ' ') -WorkingDirectory $Root
  Write-Ok 'game launched'
}

function Cmd-Editor {
  Assert-Engine
  Start-Process -FilePath $GodotGui -ArgumentList ('-e --path ' + (Quote-Arg $GameDir)) -WorkingDirectory $Root
  Write-Ok 'editor launched'
}

function Cmd-Export {
  $debug = [bool](Get-Opt 'debug' $false)
  $outDir = Join-Path $Root 'builds\windows'
  New-Item -ItemType Directory -Force -Path $outDir | Out-Null
  $exe = Join-Path $outDir "$GameName.exe"
  [void](Cmd-Import)
  $mode = if ($debug) { '--export-debug' } else { '--export-release' }
  Write-Step "Exporting ($mode) -> $exe"
  $r = Invoke-Locked { Invoke-Godot @('--headless', '--path', $GameDir, $mode, 'Windows Desktop', $exe) -TimeoutSec 900 }
  if ($r.Code -ne 0 -or -not (Test-Path $exe)) { Write-Bad "export FAILED (exit $($r.Code))"; exit 1 }
  Write-Ok ("exported {0} ({1:N1} MB)" -f $exe, ((Get-Item $exe).Length / 1MB))
}

function Cmd-Verify {
  & $PSCommandPath check;  if ($LASTEXITCODE -ne 0) { exit 1 }
  & $PSCommandPath test;   if ($LASTEXITCODE -ne 0) { exit 1 }
  & $PSCommandPath smoke;  if ($LASTEXITCODE -ne 0) { exit 1 }
  Write-Ok 'verify passed (check + test + smoke)'
}

function Cmd-Api {
  $pos = Get-Positional
  if ($pos.Count -eq 0) { throw 'Usage: dev api <Class>[.member] [--full]' }
  $full = [bool](Get-Opt 'full' $false)
  $parts = $pos[0] -split '\.', 2
  $cls = $parts[0]; $member = if ($parts.Count -gt 1) { $parts[1] } else { '' }
  $docs = Join-Path $EngineDir 'docs'
  $file = Get-ChildItem $docs -Recurse -Filter "$cls.xml" | Select-Object -First 1
  if (-not $file) { throw "Class '$cls' not found in engine/docs (case-sensitive name)." }
  [xml]$x = Get-Content $file.FullName -Raw -Encoding UTF8
  $c = $x.class
  function Fmt-Params($node) { return (@($node.param) | Where-Object { $_ } | ForEach-Object { $s = "$($_.name): $($_.type)"; if ($_.default) { $s += " = $($_.default)" }; $s }) -join ', ' }
  function Get-Text($n) { if ($n -is [string]) { return $n }; if ($n) { return $n.InnerText }; return "" }
  function Clean([string]$t) { if (-not $t) { return '' }; return (($t -replace '\s+', ' ').Trim()) }
  if ($member) {
    $hits = @()
    foreach ($m in @($c.methods.method)) { if ($m -and $m.name -eq $member) { $hits += "method $($m.name)($(Fmt-Params $m)) -> $($m.return.type) $($m.qualifiers)`n  $(Clean (Get-Text $m.description))" } }
    foreach ($m in @($c.members.member)) { if ($m -and $m.name -eq $member) { $hits += "property $($m.name): $($m.type) = $($m.default)`n  $(Clean (Get-Text $m))" } }
    foreach ($m in @($c.signals.signal)) { if ($m -and $m.name -eq $member) { $hits += "signal $($m.name)($(Fmt-Params $m))`n  $(Clean (Get-Text $m.description))" } }
    foreach ($m in @($c.constants.constant)) { if ($m -and $m.name -eq $member) { $hits += "const $($m.name) = $($m.value) [$($m.enum)]`n  $(Clean (Get-Text $m))" } }
    if ($hits.Count -eq 0) { Write-Bad "$cls has no member '$member' (inherited members live in the parent class: $($c.inherits))"; exit 1 }
    $hits | ForEach-Object { Write-Host $_ }
    return
  }
  Write-Host "class $($c.name) extends $($c.inherits)"
  Write-Host "  $(Clean $c.brief_description)"
  if ($full) { Write-Host "  $(Clean $c.description)" }
  Write-Host '-- properties'
  foreach ($m in @($c.members.member)) { if ($m) { Write-Host "  $($m.name): $($m.type) = $($m.default)" } }
  Write-Host '-- methods'
  foreach ($m in @($c.methods.method)) { if ($m) { Write-Host "  $($m.name)($(Fmt-Params $m)) -> $($m.return.type) $($m.qualifiers)" } }
  Write-Host '-- signals'
  foreach ($m in @($c.signals.signal)) { if ($m) { Write-Host "  $($m.name)($(Fmt-Params $m))" } }
  Write-Host '-- constants'
  foreach ($m in @($c.constants.constant)) { if ($m) { Write-Host "  $($m.name) = $($m.value) [$($m.enum)]" } }
}

function Cmd-Godot {
  $r = Invoke-Locked { Invoke-Godot $script:Rest -TimeoutSec 900 }
  exit $r.Code
}

function Cmd-Help {
  @'
dev.cmd <command> [options]

  setup                     Download/verify Godot + templates, generate API docs, import
  editor                    Open the Godot editor on game/
  run [scene]               Launch the game in a window (for playing)
  import                    Headless import (refresh .godot cache, class names, .uid files)
  check [paths...]          Import + load every script/scene; fail on errors.
                            With paths (e.g. scenes/player) only those files are validated.
  test [--select=file] [--test=name]   Run GUT tests headless
  smoke [scene] [--frames=600] [--hold=action@a-b] [--click=X:Y@f] [--aim=X:Y@f]
                            Run the game headless for N frames; fail on runtime errors
  shot [scene] [--frames=60,120] [--name=x] [--hold=..] [--click=..] [--aim=..] [--call=method@f]
                            Windowed run that saves PNG screenshots to shots/
  export [--debug]          Export Windows build to builds/windows/
  verify                    check + test + smoke
  api <Class>[.member] [--full]   Exact Godot 4.8 API from engine/docs
  docs                      Regenerate engine/docs
  godot <args...>           Run the pinned Godot console binary
'@ | Write-Host
}

switch ($Command.ToLower()) {
  'setup'  { Cmd-Setup }
  'docs'   { Cmd-Docs }
  'import' { $r = Cmd-Import; if ($r.Code -ne 0) { exit $r.Code }; Write-Ok 'import done' }
  'check'  { Cmd-Check }
  'test'   { Cmd-Test }
  'smoke'  { Cmd-Smoke }
  'shot'   { Cmd-Shot }
  'run'    { Cmd-Run }
  'play'   { Cmd-Run }
  'editor' { Cmd-Editor }
  'export' { Cmd-Export }
  'verify' { Cmd-Verify }
  'api'    { Cmd-Api }
  'godot'  { Cmd-Godot }
  default  { Cmd-Help }
}
exit 0
