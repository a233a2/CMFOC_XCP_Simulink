# Standalone model, no Kinco objects and no power-stage enable.
param([Parameter(Mandatory)][string]$Project,[string]$GccRoot,
      [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z][a-zA-Z0-9_]{0,31}$')][string]$Name)
$ErrorActionPreference='Stop'
if(!$GccRoot){$GccRoot=Join-Path $PSScriptRoot 'tools/arm-gcc'}
Set-StrictMode -Version Latest
Push-Location $PSScriptRoot
try {
 $out=(Resolve-Path -LiteralPath $Project).Path
 if((Split-Path $out -Leaf) -cne $Name){throw 'Wrong model directory'}
 $cc=Join-Path $GccRoot bin/arm-none-eabi-gcc.exe
 $objcopy=Join-Path $GccRoot bin/arm-none-eabi-objcopy.exe
 $top=Get-Content -LiteralPath "$out/$Name.json" -Raw|ConvertFrom-Json
 $task=Get-Content -LiteralPath "$out/CM31_Task.json" -Raw|ConvertFrom-Json
 $cfg=Get-Content -LiteralPath "$out/config.json" -Raw|ConvertFrom-Json
 if($cfg.Axis -notin 1,2 -or $cfg.Baud -ne 6000000 -or $cfg.PwmHz -notin 10000,20000 -or
    $cfg.FastHz -notin 10000,20000 -or $cfg.FastHz -gt $cfg.PwmHz -or
    $cfg.DeadtimeNs -lt 100 -or $cfg.DeadtimeNs -gt 1500){throw 'Invalid scheduler configuration'}
 New-Item -ItemType Directory -Force "$out/obj"|Out-Null
 @"
#define CM31_BAUD 6000000
#define AXIS_INDEX $([int]$cfg.Axis-1)U
#define CARRIER $([int]$cfg.PwmHz)U
#define TASK_HZ $([int]$cfg.FastHz)U
#define DEAD_NS $([int]$cfg.DeadtimeNs)U
"@ | Set-Content -LiteralPath "$out/cm31_config.h" -Encoding ascii
 @"
#include "$Name.h"
#define XCP_MODEL ${Name}_M
#define PROJECT_PARAMS ${Name}_P
#define PROJECT_INPUT ${Name}_U
#define OUT ${Name}_Y
#define PROJECT_STEP ${Name}_step
#define PROJECT_INIT ${Name}_initialize
#define PROJECT_END ${Name}_terminate
void project_start(void);
void project_request(const float *request);
"@ |Set-Content -LiteralPath "$out/project_model.h" -Encoding ascii
 $ProjectMode=$true
 $NoDrive=$true
 $ImageName=$Name
 $moreSources=@($task.sources)
 $includes=@('firmware','firmware/bsp','firmware/Drivers/CMSIS/Include','firmware/Drivers/CMSIS/GD32F527/Include','firmware/Drivers/GD32F527/Include',$out,"$out/generated/CM31_Task_ert_rtw")
 . ./tools/arm_link.ps1
}finally{Pop-Location}
