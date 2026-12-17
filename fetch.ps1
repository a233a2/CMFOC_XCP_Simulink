# Fetch only the exact firmware pairs pinned to the dual release.
[CmdletBinding()]
param([ValidateSet('ABZ','SMO','Both')][string]$Example='Both')
$ErrorActionPreference='Stop'
$repo='https://github.com/a233a2/CMFOC_XCP_Simulink/releases/download'
foreach($name in 'ABZ','SMO'){
    if($Example -ne 'Both' -and $name -ne $Example){continue}
    $dir=Join-Path $PSScriptRoot "Examples/$name"
    $kit=Get-Content "$dir/release.json" -Raw | ConvertFrom-Json
    $fw=Join-Path $PSScriptRoot 'build/firmware'
    if(Test-Path "$fw/$name.json"){throw "Local build present in $fw. Use a new folder."}
    New-Item -ItemType Directory -Force $fw | Out-Null
    foreach($ext in 'elf','hex'){
        $file="CM31_M1_XCP.$ext"
        $dest=Join-Path $fw $file
        if(Test-Path -LiteralPath $dest){
            if((Get-FileHash $dest).Hash -ne $kit.$ext){throw "Unexpected existing $dest"}
            continue
        }
        $tmp=Join-Path $fw ([IO.Path]::GetRandomFileName())
        Invoke-WebRequest -Uri "$repo/$($kit.tag)/$file" -OutFile $tmp
        if((Get-FileHash $tmp).Hash -ne $kit.$ext){throw "Hash mismatch $file"}
        Move-Item -LiteralPath $tmp -Destination $dest
    }
    Write-Host "Verified $name $($kit.tag)"
}
