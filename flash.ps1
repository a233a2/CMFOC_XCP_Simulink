param([Parameter(Mandatory)][string]$OpenOcdRoot,[switch]$ProbeOnly)
$ErrorActionPreference='Stop'
$exe=Join-Path $OpenOcdRoot 'bin/openocd.exe'
$opts=@('-s',(Join-Path $OpenOcdRoot 'openocd/scripts'),'-f','interface/cmsis-dap.cfg','-f',"$PSScriptRoot/tools/gd32f527rm.cfg",'-c','gdb port disabled','-c','telnet port disabled','-c','tcl port disabled')
if($ProbeOnly){$opts+=@('-c','reset_config none connect_deassert_srst','-c','init','-c','targets')}else{
 $hex=(Resolve-Path "$PSScriptRoot/models/build/firmware/CM31_M1_XCP.hex").Path.Replace('\','/')
 if($hex -match '[{}]'){throw 'No Tcl braces in path'}
 $opts+=@('-c',("program {"+$hex+"} verify"),'-c','reset halt','-c','cortex_m vector_catch none','-c','resume','-c','sleep 300','-c','poll','-c','if {![string equal [gd32f527rm.cpu curstate] running]} {error {not running}}')
}
& $exe @opts -c shutdown
if($LASTEXITCODE){throw "OpenOCD error $LASTEXITCODE"}
