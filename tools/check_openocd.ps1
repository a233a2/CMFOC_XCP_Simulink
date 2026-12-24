# Windows x64 GD32 Embedded Builder v1.5.12_Rel. No init, no probe, no flash.
param([string]$Root=(Join-Path $PSScriptRoot 'openocd'))
$ErrorActionPreference='Stop'
$rootPath=(Resolve-Path -LiteralPath $Root).Path
[string[]]$names=Get-ChildItem -LiteralPath $rootPath -Recurse -File -Force | ForEach-Object {
    [IO.Path]::GetRelativePath($rootPath,$_.FullName).Replace('\','/')
}
[array]::Sort($names,[StringComparer]::Ordinal)
$lines=foreach($name in $names){
    $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes((Join-Path $rootPath $name))))
    "$digest  $name"
}
$tree=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(($lines -join "`n"))))
if($tree -ne 'BC6F7F68096D01BC8CB59279CBC100C582A58E9C9BFF195C47B7E977AAE44558'){throw "Unexpected OpenOCD tree: $tree"}
& "$rootPath/bin/openocd.exe" -c noinit -s "$rootPath/openocd/scripts" -f interface/cmsis-dap.cfg -f "$PSScriptRoot/gd32f527rm.cfg" -c shutdown
if($LASTEXITCODE){throw 'Board configuration check failed'}
Write-Host "OPENOCD OFFLINE PASS | gd32f527 | $($names.Length) files | $tree"
