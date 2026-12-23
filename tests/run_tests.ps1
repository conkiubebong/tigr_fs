# Runs the tigrfs tests. From a clean checkout:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_tests.ps1 [-Daomai <daomai.exe>] [-NoLinux]
# Needs tigr_win32 checked out next to this repository.
# Windows: pure path and package tests (`daomai run`) and the adapter tests as a native build.
# Linux:   the same cross-built with --target linux-x64 and run in WSL (distribution Debian).
param(
    [string]$Daomai = 'daomai',
    [switch]$NoLinux,
    [string]$Distro = 'Debian'
)
$ErrorActionPreference = 'Stop'
if (-not $NoLinux) {
    $wslReady = $false
    try { & wsl.exe -d $Distro -e true *> $null; $wslReady = ($LASTEXITCODE -eq 0) } catch { }
    if (-not $wslReady) { $NoLinux = $true; Write-Host 'WSL distribution not available: Linux steps skipped' }
}
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$fail = 0
function Step([string]$name, [scriptblock]$body) {
    Write-Host "== $name"
    & $body
    if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $name (exit $LASTEXITCODE)"; $script:fail++ }
}
$win32 = Join-Path (Split-Path -Parent $root) 'tigr_win32'
if (-not (Test-Path $win32)) { throw "dependency not found: $win32" }
New-Item -ItemType Directory -Force out | Out-Null

# Fixture made by PowerShell, not by Tigr: bytes, a Unicode name, a sub folder, an empty file.
$fx = Join-Path $root 'out\fixture'
if (Test-Path $fx) { Remove-Item -Recurse -Force $fx }
New-Item -ItemType Directory -Force "$fx\sub" | Out-Null
$bytes = New-Object byte[] 70000
for ($i = 0; $i -lt 70000; $i++) { $bytes[$i] = ($i * 7 + 3) % 256 }
[IO.File]::WriteAllBytes("$fx\data.bin", $bytes)
$e = [string][char]0xe9; $jp = [string][char]0x65e5 + [char]0x672c
[IO.File]::WriteAllText("$fx\uni$e-$jp.txt", "h${e}llo $jp`n", (New-Object Text.UTF8Encoding $false))
[IO.File]::WriteAllBytes("$fx\sub\empty", (New-Object byte[] 0))
(Get-Item "$fx\data.bin").LastWriteTime = [datetime]'2024-05-06 07:08:09'
# A junction (needs no privilege) for the symlink-like code paths of the Windows adapter.
$jx = Join-Path $root 'out\fixture_junc'
if (Test-Path $jx) { if (Test-Path "$jx\link") { [IO.Directory]::Delete("$jx\link") }; Remove-Item -Recurse -Force $jx }
New-Item -ItemType Directory -Force "$jx\target" | Out-Null
[IO.File]::WriteAllText("$jx\target\file.txt", '123')
cmd /c mklink /J "$jx\link" "$jx\target" | Out-Null

function Check-Fixture([string]$dir) {
    $b = [IO.File]::ReadAllBytes("$dir\from_tigr.bin")
    $ok = ($b.Length -eq 1000)
    for ($i = 0; $ok -and $i -lt 1000; $i++) { if ($b[$i] -ne (($i * 11 + 1) % 256)) { $ok = $false } }
    if ($ok) { $ok = ([IO.File]::ReadAllText("$dir\from_tigr_atomic.txt") -eq "ok`n") }
    if ($ok) { $ok = ([IO.File]::ReadAllText("$dir\from_tigr_uni$e.txt", [Text.Encoding]::UTF8) -eq "$([char]0xfc)n$([char]0xef)`n") }
    if (-not $ok) { Write-Host "FAILED: files written by Tigr do not match (checked outside Tigr)"; $script:fail++ } else { Write-Host "files written by Tigr verified outside Tigr" }
}

foreach ($n in 'test_path_go', 'test_path_rust', 'test_package') {
    Step "windows $n (daomai run)" { & $Daomai run --path . "tests\$n.tg" }
}
$gen = (Get-Content tests\test_fs.tg -Raw -Encoding utf8)
[IO.File]::WriteAllText("$root\out\gen_windows.tg", $gen.Replace('tigrfs_ADAPTER', 'tigrfs_windows'), (New-Object Text.UTF8Encoding $false))
Step 'windows adapter build' { & $Daomai build --path . --path tests --path $win32 out\gen_windows.tg -o out\gen_windows.exe }
Step 'windows adapter run' { & .\out\gen_windows.exe $fx }
Check-Fixture $fx

if (-not $NoLinux) {
    $wslRoot = (wsl -d $Distro -- wslpath -a ($root -replace '\\', '/')).Trim()
    [IO.File]::WriteAllText("$root\out\gen_linux.tg", $gen.Replace('tigrfs_ADAPTER', 'tigrfs_linux'), (New-Object Text.UTF8Encoding $false))
    foreach ($n in 'test_path_go', 'test_path_rust', 'test_package') {
        Step "linux build $n" { & $Daomai build --path . "tests\$n.tg" -o "out\$n.elf" --target linux-x64 }
        Step "linux run $n" { wsl -d $Distro -- bash -c "cd '$wslRoot' && ./out/$n.elf" }
    }
    Step 'linux adapter build' { & $Daomai build --path . --path tests out\gen_linux.tg -o out\gen_linux.elf --target linux-x64 }
    Remove-Item -Recurse -Force "$fx\from_tigr*" -ErrorAction SilentlyContinue
    Step 'linux adapter run (fixture on the Windows drive)' { wsl -d $Distro -- bash -c "cd '$wslRoot' && ./out/gen_linux.elf out/fixture" }
    Check-Fixture $fx
    # Same suite on the native Linux file system (ext4 under WSL), with its own fixture copy.
    Step 'linux adapter run (ext4, /tmp)' { wsl -d $Distro -- bash -c "rm -rf /tmp/tgfs_fx && cp -r '$wslRoot/out/fixture' /tmp/tgfs_fx && rm -f /tmp/tgfs_fx/from_tigr* && cd '$wslRoot' && ./out/gen_linux.elf /tmp/tgfs_fx && rm -rf /tmp/tgfs_fx" }
}
if ($fail -gt 0) { Write-Host "$fail step(s) failed"; exit 1 }
Write-Host 'all steps passed'
