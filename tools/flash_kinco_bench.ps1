param([Parameter(Mandatory)][string]$OpenOcdRoot,[Parameter(Mandatory)][string]$Hex,
      [Parameter(Mandatory)][string]$Expected)
$ErrorActionPreference='Stop'
$path=(Resolve-Path -LiteralPath $Hex).Path
$stamp=Get-Content -LiteralPath (Join-Path (Split-Path $path) stamp.json) -Raw | ConvertFrom-Json
if($stamp.noDrive -ne $false -or $stamp.cfg.ABZ -ne $true -or $stamp.cfg.Drive -ne $true -or $stamp.cfg.Reference -ne $stamp.cfg.Start.SingleRpm -or $stamp.cfg.LoadA -ne 0 -or $stamp.hex -ne $Expected -or (Get-FileHash -LiteralPath $path).Hash -ne $Expected){throw 'Kinco bench image mismatch'}
$hex=$path.Replace('\','/')
$exe=Join-Path $OpenOcdRoot 'bin/openocd.exe'
$opts=@('-s',(Join-Path $OpenOcdRoot 'openocd/scripts'),'-f','interface/cmsis-dap.cfg','-f',"$PSScriptRoot/gd32f527rm.cfg",'-c','gdb port disabled','-c','telnet port disabled','-c','tcl port disabled')
 if($hex -match '[{}]'){throw 'No Tcl braces in path'}
 $opts+=@('-c','reset_config none connect_deassert_srst','-c','init','-c','sleep 400','-c','if {([mrw 0x40010044] & 0x8000) || ([mrw 0x40010444] & 0x8000)} {error {PWM active}}')
 $opts+=@('-c',("program {"+$hex+"} verify"),'-c','reset halt','-c','cortex_m vector_catch none','-c','resume','-c','sleep 300','-c','poll','-c','if {![string equal [gd32f527rm.cpu curstate] running]} {error {not running}}')
& $exe @opts -c shutdown
if($LASTEXITCODE){throw "OpenOCD error $LASTEXITCODE"}
