param([ValidateSet('ABZ','SMO')][string]$Example='ABZ',
      [string]$OpenOcdRoot,[switch]$ProbeOnly,[switch]$RequireNoDrive)
$ErrorActionPreference='Stop'
if(!$OpenOcdRoot){$OpenOcdRoot=Join-Path $PSScriptRoot 'tools/openocd'}
$exe=Join-Path $OpenOcdRoot 'bin/openocd.exe'
$opts=@('-s',(Join-Path $OpenOcdRoot 'openocd/scripts'),'-f','interface/cmsis-dap.cfg','-f',"$PSScriptRoot/tools/gd32f527rm.cfg",'-c','gdb port disabled','-c','telnet port disabled','-c','tcl port disabled')
if($ProbeOnly){$opts+=@('-c','reset_config none connect_deassert_srst','-c','init','-c','targets')}else{
 $dir="$PSScriptRoot/support/$Example"
 $fw="$PSScriptRoot/build/firmware"
 $manifest=if(Test-Path "$fw/$Example.json"){"$fw/$Example.json"}else{"$dir/release.json"}
 $kit=Get-Content $manifest -Raw | ConvertFrom-Json
 if((Get-FileHash "$PSScriptRoot/CMFOC31_lib.slx").Hash -ne $kit.library){throw 'Unexpected hardware library'}
 if($RequireNoDrive -and $kit.noDrive -ne $true){throw 'Refusing to flash a drive-capable image'}
 foreach($ext in 'hex','elf','slx'){
    $file=if($ext -eq 'slx'){"$PSScriptRoot/Examples/$Example/CM31_M1_XCP.slx"}else{"$fw/CM31_M1_XCP.$ext"}
    if((Get-FileHash -LiteralPath $file).Hash -ne $kit.$ext){throw "Mismatched $ext, flash cancelled"}
 }
 Write-Host "Target: CMFOC3.1 | $Example | $($kit.tag)"
 $hex=(Resolve-Path "$PSScriptRoot/build/firmware/CM31_M1_XCP.hex").Path.Replace('\','/')
 if($hex -match '[{}]'){throw 'No Tcl braces in path'}
 $opts+=@('-c',("program {"+$hex+"} verify"),'-c','reset halt','-c','cortex_m vector_catch none','-c','resume','-c','sleep 300','-c','poll','-c','if {![string equal [gd32f527rm.cpu curstate] running]} {error {not running}}')
}
& $exe @opts -c shutdown
if($LASTEXITCODE){throw "OpenOCD error $LASTEXITCODE"}
