param([Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference='Stop'
$dir=Join-Path $PSScriptRoot "../build/check-$([guid]::NewGuid())"
Expand-Archive -LiteralPath $Archive -DestinationPath $dir
foreach($p in 'ABZ','SMO'){
    $folder=Join-Path $dir "Examples/$p"
    & "$dir/deploy.ps1" -Example $p
    if(Test-Path "$dir/build/firmware/$p.json"){throw 'Unexpected local metadata'}
    if(Test-Path "$folder/build/generated"){throw 'Unexpected cache'}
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
