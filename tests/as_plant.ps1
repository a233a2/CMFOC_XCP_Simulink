param([Parameter(Mandatory)][string]$Project)
# Offline only. Point Project to .cm31/DriveLab produced by drive25_smoke.
$ErrorActionPreference='Stop'
$b=(Resolve-Path -LiteralPath $Project).Path
$cfg=Get-Content -Raw -LiteralPath "$b/config.json" |ConvertFrom-Json
if(!$cfg.ASDrive -or $cfg.Reference -ne 30 -or $cfg.Motor.PolePairs -ne 7){throw 'Expected DengFOC AS5600Drive, 30 rpm'}
$f=New-Item -ItemType Directory -Path (Join-Path $PSScriptRoot "../build/fixture-$([guid]::NewGuid())")
foreach($h in 'axis','bsp_board','bsp_pwm_adc','enc_abz','cm31_config','cm31_as5600'){
    Set-Content (Join-Path $f "$h.h") '/* Only on the host */' -Encoding ascii
}
$t="$b/generated/CM31_Task_ert_rtw"
$l="$b/generated/CM31_Load_ert_rtw"
$exe=Join-Path $f 'plant.exe'
gcc -O2 "-I$f" "-I$b" "-I$t" "-I$l" "$PSScriptRoot/as_plant_test.c" "$t/CM31_Task.c" "$l/CM31_Load.c" -o $exe
if($LASTEXITCODE){throw 'Host build failed'}
foreach($i in 0..35){
    $a=($i*[math]::PI/126).ToString('R',[cultureinfo]::InvariantCulture)
    foreach($dir in 1,-1){
        & $exe $a $dir
        if($LASTEXITCODE){throw "Plant failed at angle $a direction $dir"}
    }
}
