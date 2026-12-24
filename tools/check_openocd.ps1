# Windows x64 GD32 Embedded Builder v1.5.12_Rel. No init, no probe, no flash.
param([string]$Root=(Join-Path $PSScriptRoot 'openocd'))
$ErrorActionPreference='Stop'
$rootPath=(Resolve-Path -LiteralPath $Root).Path
$tree=& "$PSScriptRoot/tree_hash.ps1" $rootPath
if($tree -ne 'BC6F7F68096D01BC8CB59279CBC100C582A58E9C9BFF195C47B7E977AAE44558'){throw "Unexpected OpenOCD tree: $tree"}
& "$rootPath/bin/openocd.exe" -c noinit -s "$rootPath/openocd/scripts" -f interface/cmsis-dap.cfg -f "$PSScriptRoot/gd32f527rm.cfg" -c shutdown
if($LASTEXITCODE){throw 'Board configuration check failed'}
Write-Host "OPENOCD OFFLINE PASS | gd32f527 | $tree"
