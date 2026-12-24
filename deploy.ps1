# Explicitly separate local preparation from hardware access.
[CmdletBinding()]
param(
    [ValidateSet('ABZ','SMO')][string]$Example='ABZ',
    [switch]$Build, [switch]$Flash,
    [string]$Matlab='matlab.exe',
    [string]$GccRoot=(Join-Path $HOME '.eide\tools\gcc_arm'),
    [string]$OpenOcdRoot=(Join-Path $PSScriptRoot 'tools/openocd')
)
$ErrorActionPreference='Stop'
$Example=$Example.ToUpperInvariant()
if($Build){
    & "$PSScriptRoot/build.ps1" -Example $Example -Matlab $Matlab -GccRoot $GccRoot
}
$dir=Join-Path $PSScriptRoot "support/$Example"
$fw=Join-Path $PSScriptRoot 'build/firmware'
$local=Test-Path "$fw/$Example.json"
$manifest=if($local){"$fw/$Example.json"}else{"$dir/release.json"}
$kit=Get-Content $manifest -Raw | ConvertFrom-Json
if($local -and $kit.tag -ne "LOCAL-DUAL"){throw 'Local build profile mismatch'}
if($local -and (Get-FileHash "$dir/build/config.json").Hash -ne $kit.config){throw 'Rebuild local firmware'}
if((Get-FileHash "$PSScriptRoot/CMFOC31_lib.slx").Hash -ne $kit.library){throw 'Unexpected hardware library'}
foreach($ext in 'hex','elf','slx'){
    $file=if($ext -eq 'slx'){"$PSScriptRoot/Examples/$Example/CM31_M1_XCP.slx"}else{"$fw/CM31_M1_XCP.$ext"}
    if((Get-FileHash -LiteralPath $file).Hash -ne $kit.$ext){throw "Unexpected $ext. Stopping before hardware access."}
}
Write-Host "CHECK PASS | $Example | $($kit.tag) | $($kit.hex)"
if(!$Flash){Write-Host 'Offline check only. No target access.';return}
if(!$OpenOcdRoot){throw 'Supply -OpenOcdRoot to flash.'}
& "$PSScriptRoot/flash.ps1" -Example $Example -OpenOcdRoot $OpenOcdRoot -ProbeOnly
& "$PSScriptRoot/flash.ps1" -Example $Example -OpenOcdRoot $OpenOcdRoot
