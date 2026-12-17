[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('ABZ','SMO')][string]$Example,
      [string]$Matlab='matlab.exe',[string]$GccRoot=(Join-Path $env:USERPROFILE '.eide\tools\gcc_arm'),[switch]$ReuseCode)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
Push-Location $PSScriptRoot
try {
 $bin=Join-Path $GccRoot 'bin'
 $cc=Join-Path $bin 'arm-none-eabi-gcc.exe'
 $objcopy=Join-Path $bin 'arm-none-eabi-objcopy.exe'
 if (!(Test-Path $cc)){throw "Cannot find $cc"}
 $Example=$Example.ToUpperInvariant()
 $modelDir="Examples/$Example"
 $out="$modelDir/build/firmware"
 New-Item -ItemType Directory -Force "$out/obj" | Out-Null
 if (!$ReuseCode) {
    & $Matlab -wait -logfile "$out/generate.log" -batch "CMFOC_Select('$Example');generate_code"
    if ($LASTEXITCODE){throw 'ERT failed'}
 }
 $cfg=Get-Content $modelDir/build/config.json -Raw | ConvertFrom-Json
 $top=Get-Content $modelDir/build/CM31_M1_XCP.json -Raw | ConvertFrom-Json
 $foc=Get-Content $modelDir/build/CM31_M1_FOC.json -Raw | ConvertFrom-Json
 $m2=Get-Content $modelDir/build/CM31_M2_FOC.json -Raw | ConvertFrom-Json
 foreach ($name in 'CM31_M1_FOC','CM31_M2_FOC','CM31_M1_XCP'){
   foreach ($file in "$modelDir/CM31_M1_XCP.slx",'PreRUN.m',"$modelDir/setup31.m","$modelDir/cm31_mode.m","$modelDir/generate_code.m",'CMFOC_SetupModel.m' ){
      if ((Get-Item $file).LastWriteTimeUtc -gt (Get-Item "$modelDir/build/$name.json").LastWriteTimeUtc){throw 'Regenerate code after model or configuration changes'}
   }
 }
 if ($top.release -ne '2024b' -or $foc.release -ne '2024b'){throw 'Use MATLAB R2024b'}
 $hdr=foreach($key in 'Baud','CPR','PolePairs','Rs','Ld','Lq','Flux','Inertia','Drag','AlignA','TripA','DynoTripA','BrakeTripA','BrakeMaxA','BrakeSlew','FastTripA','FastBrakeTripA','FastBrakeA','FastSlew','MaxRpm','TrialMs'){
    $val=([double]$cfg.$key).ToString('G12',[Globalization.CultureInfo]::InvariantCulture)
    "#define CM31_$($key.ToUpperInvariant()) ($val)"
 }
 if($Example -eq 'SMO'){
    $hdr+="#define CM31_SMOTAKEOVER ($(([double]$cfg.SmoTakeover).ToString('G12',[Globalization.CultureInfo]::InvariantCulture)))"
 }
 $hdr+="#define CM31_USE_SMO $([int]($Example -eq 'SMO'))"
 $hdr | Set-Content "$out/cm31_config.h" -Encoding ascii
 $includes=@('firmware','firmware/bsp','firmware/Drivers/CMSIS/Include','firmware/Drivers/CMSIS/GD32F527/Include','firmware/Drivers/GD32F527/Include',$out,"$modelDir/build/generated/CM31_M2_FOC_ert_rtw")
 $flags=@('-mcpu=cortex-m33','-mthumb','-mfpu=fpv5-sp-d16','-mfloat-abi=hard')
 $base=$flags+@('-O2','-fno-math-errno','-gdwarf-4','-ffunction-sections','-fdata-sections','-DGD32F527','-DHXTAL_VALUE=8000000U','-DCMFOC3_CLOCK_192M','-DCMFOC_HW_REV_31','-DCMFOC3_SENSORLESS_MODEL','-DCMFOC3_KINCO','-DXCP_CUSTOM_PLATFORM','-DEXTMODE_DISABLE_ARGS_PROCESSING','-DEXTMODE_DISABLEPRINTF','-DON_TARGET_WAIT_FOR_START=1','-DXCP_SERIAL_HEADER_FORMAT=4','-DXCP_SERIAL_TAIL_FORMAT=2')
 $base+=@($includes | ForEach-Object {"-I$_"})
 # Keep DWARF variables for XCP, but avoid embedding local project and MATLAB paths.
 $extern=$top.includes | Where-Object {$_ -match '[\\/]extern[\\/]include$'} | Select-Object -First 1
 $roots=@{project=$PSScriptRoot;toolchain=(Resolve-Path $GccRoot).Path}
 if($extern){$roots.matlab=Split-Path (Split-Path $extern)}
 foreach($key in $roots.Keys){
    $dir=$roots[$key]
    $base+=@("-fdebug-prefix-map=$dir=$key","-fdebug-prefix-map=$($dir.Replace('\','/'))=$key")
 }
 $sources=@(Get-ChildItem firmware,firmware/bsp,firmware/Startup -File | Where-Object {$_.Extension -in '.c','.S'} | ForEach-Object {$_.FullName})
 $sources+=@('adc','dbg','exti','fwdgt','gpio','misc','rcu','syscfg','timer'| ForEach-Object {"firmware/Drivers/GD32F527/Source/gd32f527_$_.c"})
 $sources+=@($top.sources + $foc.sources + $m2.sources | Where-Object {(Split-Path $_ -Leaf) -notin 'ert_main.c','xcp_platform_default.c','rtiostream_serial.c','rt_main.c'})
 $seen=@{}
 $objects=foreach($src in $sources){
    $leaf=Split-Path $src -Leaf
    if($seen[$leaf]){throw "Duplicate source $leaf"}
    $seen[$leaf]=$true
    $obj="$out/obj/$leaf.o"
    $meta=if ($leaf -in 'CM31_M2_FOC.c','load_axis.c'){$m2}elseif ($leaf -in 'CM31_M1_FOC.c','axis.c'){$foc}else{$top}
    $args1=$base+@($meta.defines | Where-Object {$_ -notmatch '^-D(ON_TARGET_WAIT_FOR_START|HAVESTDIO|XCP_EXTMODE_RUN_BACKGROUND_FLUSH)(=|$)'})
    $args1+=@($meta.includes | ForEach-Object {"-I$_"})
    if($leaf -like '*.c'){$args1+='-std=c11'}
    if($src -match '[\\/]firmware[\\/](bsp[\\/])?[^\\/]+\.c$'){$args1+=@('-Wall','-Wextra','-Werror')}
    & $cc @args1 -c $src -o $obj
    if($LASTEXITCODE){throw "Compile error $leaf"}
    $obj
 }
 if(!$seen['xcp_frame_serial.c']){throw 'Expected serial XCP'}
 $elf="$out/CM31_M1_XCP.elf"
 $link=$flags+@('-nostartfiles','--specs=nano.specs','--specs=nosys.specs','-Tfirmware/Linker/gd32f527xM_flash.ld','-Wl,--gc-sections','-Wl,--defsym=__stack_size=16384',"-Wl,-Map=$out/fw.map",'-Wl,--print-memory-usage')
 & $cc @link -o $elf @objects -lm
 if($LASTEXITCODE){throw 'Link error'}
 & $objcopy -O ihex $elf "$out/CM31_M1_XCP.hex"
 if($LASTEXITCODE){throw 'objcopy error'}
 $src=Get-Content "$modelDir/build/generated/CM31_M1_XCP_ert_rtw/CM31_M1_XCP.c" -Raw
 $words=[regex]::Matches($src,'Sizes\.checksums\[\d\]\s*=\s*\((\d+)U\)')
 if($words.Count -ne 4){throw 'Missing XCP checksum'}
 $kit=@{tag="LOCAL-$Example";checksum=@($words | ForEach-Object {[long]$_.Groups[1].Value});
    slx=(Get-FileHash "$modelDir/CM31_M1_XCP.slx").Hash.ToLowerInvariant()
    hex=(Get-FileHash "$out/CM31_M1_XCP.hex").Hash.ToLowerInvariant()
    elf=(Get-FileHash $elf).Hash.ToLowerInvariant()
    config=(Get-FileHash "$modelDir/build/config.json").Hash.ToLowerInvariant()}
 $kit | ConvertTo-Json | Set-Content "$out/local.json" -Encoding ascii
 Get-FileHash -LiteralPath "$out/CM31_M1_XCP.hex"
}finally{Pop-Location}
