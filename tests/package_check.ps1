param([Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference='Stop'
$dir=Join-Path $PSScriptRoot "../build/check-$([guid]::NewGuid())"
Expand-Archive -LiteralPath $Archive -DestinationPath $dir
foreach($p in 'ABZ','SMO'){
    $folder=Join-Path $dir "Examples/$p"
    & "$dir/deploy.ps1" -Example $p
    if(Test-Path "$folder/build/firmware/local.json"){throw 'Unexpected local metadata'}
    if(Test-Path "$folder/build/generated"){throw 'Unexpected cache'}
}
if(Test-Path "$dir/local"){throw 'Port leaked'}
# Corrupt only a disposable extracted copy. No target commands.
$fake="$dir/Examples/ABZ/build/firmware/CM31_M1_XCP.elf"
Copy-Item -LiteralPath "$dir/Examples/SMO/build/firmware/CM31_M1_XCP.elf" -Destination $fake -Force
$caught=$false
try{& "$dir/deploy.ps1" -Example ABZ}catch{
    if($_.Exception.Message -notmatch 'Unexpected elf'){throw}
    $caught=$true
}
if(!$caught){throw 'Swapped ELF accepted'}
Write-Host 'PACKAGE PASS | swapped ELF rejected'
