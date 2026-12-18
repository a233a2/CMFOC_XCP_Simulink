param([Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference='Stop'
$dir=Join-Path $PSScriptRoot "../build/check-$([guid]::NewGuid())"
Expand-Archive -LiteralPath $Archive -DestinationPath $dir
$dual=@(Get-ChildItem "$dir/Examples/DualFOC" -Force -Name | Sort-Object)
if(($dual -join ',') -ne 'DualFOC.slx,PreRUN.m'){throw 'Unexpected DualFOC files'}
Write-Host 'PACKAGE PASS | DualFOC model and PreRUN'
foreach($p in 'ABZ','SMO'){
    $folder=Join-Path $dir "Examples/$p"
    $names=@(Get-ChildItem -LiteralPath $folder -Force | Sort-Object Name | ForEach-Object Name)
    if(($names -join ',') -ne 'CM31_M1_XCP.slx,PreRUN.m'){throw "Unexpected files in $folder"}
    & "$dir/deploy.ps1" -Example $p
    if(Test-Path "$dir/build/firmware/$p.json"){throw 'Unexpected local metadata'}
    if(Test-Path "$dir/support/$p/build/generated"){throw 'Unexpected cache'}
}
if(Test-Path "$dir/local"){throw 'Port leaked'}
# Corrupt only a disposable extracted copy. No target commands.
$fake="$dir/build/firmware/CM31_M1_XCP.elf"
Add-Content -LiteralPath $fake -Value 'tampered'
$caught=$false
try{& "$dir/deploy.ps1" -Example ABZ}catch{
    if($_.Exception.Message -notmatch 'Unexpected elf'){throw}
    $caught=$true
}
if(!$caught){throw 'Swapped ELF accepted'}
Write-Host 'PACKAGE PASS | altered ELF rejected'
Add-Content -LiteralPath "$dir/CMFOC31_lib.slx" -Value 'tampered'
try{& "$dir/deploy.ps1" -Example SMO;throw 'Altered library accepted'}catch{
    if($_.Exception.Message -notmatch 'Unexpected hardware library'){throw}
}
Write-Host 'PACKAGE PASS | altered library rejected'
