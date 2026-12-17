[CmdletBinding()]
param([ValidateSet('ABZ','SMO')][string]$Example='ABZ',
      [string]$Matlab='matlab.exe',[string]$GccRoot=(Join-Path $env:USERPROFILE '.eide\tools\gcc_arm'),[switch]$ReuseCode,[switch]$NoDrive)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
Push-Location $PSScriptRoot
try {
 $bin=Join-Path $GccRoot 'bin'
 $cc=Join-Path $bin 'arm-none-eabi-gcc.exe'
 $objcopy=Join-Path $bin 'arm-none-eabi-objcopy.exe'
 if (!(Test-Path $cc)){throw "Cannot find $cc"}
 $Example=$Example.ToUpperInvariant()
 $modelDir="support/ABZ"
 $out="build/firmware"
 New-Item -ItemType Directory -Force "$out/obj" | Out-Null
 if (!$ReuseCode) {
    & $Matlab -wait -logfile "$out/generate.log" -batch "CMFOC_Select('ABZ');generate_code;CMFOC_Select('SMO');generate_code"
    if ($LASTEXITCODE){throw 'ERT failed'}
 }
 $abz=Get-Content support/ABZ/build/config.json -Raw | ConvertFrom-Json
 $cfg=Get-Content support/SMO/build/config.json -Raw | ConvertFrom-Json
 $readIO=Get-Content $modelDir/build/CM31_Read.json -Raw | ConvertFrom-Json
 $writeIO=Get-Content $modelDir/build/CM31_Write.json -Raw | ConvertFrom-Json
 foreach($io in 'CM31_Read','CM31_Write'){
    foreach($src in 'tools/cm31_io_model.m','CMFOC31_lib.slx','support/ABZ/generate_code.m'){
        if((Get-Item $src).LastWriteTimeUtc -gt (Get-Item "$modelDir/build/$io.json").LastWriteTimeUtc){throw 'Regenerate driver code'}
    }
 }
 # Both axes share these functions. Reject a mask that pins a shared block to one axis.
 foreach($io in 'CM31_Read','CM31_Write'){
    $code=Get-Content "$modelDir/build/generated/${io}_ert_rtw/$io.c" -Raw
    $calls=if($io -eq 'CM31_Read'){'adc','count','index'}else{'pwm'}
    foreach($call in $calls){
       if(!$code.Contains("cm31_$call(${io}_U.Channel")){throw "Missing dynamic channel for $call"}
    }
 }
 $top=Get-Content $modelDir/build/CM31_M1_XCP.json -Raw | ConvertFrom-Json
 $foc=Get-Content $modelDir/build/CM31_M1_FOC.json -Raw | ConvertFrom-Json
 $m2=Get-Content $modelDir/build/CM31_M2_FOC.json -Raw | ConvertFrom-Json
 $s1=Get-Content support/SMO/build/CM31_M1_SMO.json -Raw | ConvertFrom-Json
 $s2=Get-Content support/SMO/build/CM31_M2_SMO.json -Raw | ConvertFrom-Json
 foreach($variant in 'ABZ','SMO'){
 $modelDir="support/$variant"
 $suffix=if($variant -eq 'SMO'){'SMO'}else{'FOC'}
 foreach ($name in "CM31_M1_$suffix","CM31_M2_$suffix",'CM31_M1_XCP'){
   foreach ($file in "Examples/$variant/CM31_M1_XCP.slx","Examples/$variant/PreRUN.m",'CMFOC_Config.m',"$modelDir/cm31_mode.m","$modelDir/generate_code.m",'CMFOC_SetupModel.m','CMFOC_Gains.m','CMFOC31_lib.slx' ){
      if ((Get-Item $file).LastWriteTimeUtc -gt (Get-Item "$modelDir/build/$name.json").LastWriteTimeUtc){throw 'Regenerate code after model or configuration changes'}
   }
 }
 $src=Get-Content "$modelDir/build/generated/CM31_M1_XCP_ert_rtw/CM31_M1_XCP.c" -Raw
 if(!$src.Contains('cm31_as5600(')){throw 'Missing AS5600 panel call'}
 $words=[regex]::Matches($src,'Sizes\.checksums\[\d\]\s*=\s*\((\d+)U\)')
 if($words.Count -ne 4){throw 'Missing XCP checksum'}
 $current=@($words | ForEach-Object {[long]$_.Groups[1].Value})
 if($variant -eq 'ABZ'){$checksum=$current}
 elseif(($checksum -join ',') -ne ($current -join ',')){throw 'Incompatible XCP models'}
 }
 $modelDir='support/ABZ'
 if ($top.release -ne '2024b' -or $foc.release -ne '2024b'){throw 'Use MATLAB R2024b'}
 $hdr=foreach($key in 'Baud','CPR','PolePairs','Rs','Ld','Lq','Flux','Inertia','Drag','AlignA','TripA','DynoTripA','BrakeTripA','BrakeMaxA','BrakeSlew','FastTripA','FastBrakeTripA','FastBrakeA','FastSlew','MaxRpm','TrialMs'){
    $val=([double]$cfg.$key).ToString('G12',[Globalization.CultureInfo]::InvariantCulture)
    $other=([double]$abz.$key).ToString('G12',[Globalization.CultureInfo]::InvariantCulture)
    if($val -eq $other){
       "#define CM31_$($key.ToUpperInvariant()) ($val)"
    }elseif($key -in 'Baud','CPR','PolePairs'){
       throw "Both PreRUN files must agree on hardware field $key"
    }else{
       # axis.c consumes these only after selecting the active controller.
       "#define CM31_$($key.ToUpperInvariant()) (use_smo ? ($val) : ($other))"
    }
 }

 $hdr+="#define CM31_SMOTAKEOVER ($(([double]$cfg.SmoTakeover).ToString('G12',[Globalization.CultureInfo]::InvariantCulture)))"

 $hdr | Set-Content "$out/cm31_config.h" -Encoding ascii
 $includes=@('firmware','firmware/bsp','firmware/Drivers/CMSIS/Include','firmware/Drivers/CMSIS/GD32F527/Include','firmware/Drivers/GD32F527/Include',$out,"$modelDir/build/generated/CM31_M2_FOC_ert_rtw")
 $includes+=@('support/SMO/build/generated/CM31_M1_SMO_ert_rtw','support/SMO/build/generated/CM31_M2_SMO_ert_rtw')
 $includes+=@("$modelDir/build/generated/CM31_Read_ert_rtw","$modelDir/build/generated/CM31_Write_ert_rtw")
 $flags=@('-mcpu=cortex-m33','-mthumb','-mfpu=fpv5-sp-d16','-mfloat-abi=hard')
 $base=$flags+@('-O2','-fno-math-errno','-gdwarf-4','-ffunction-sections','-fdata-sections','-DGD32F527','-DHXTAL_VALUE=8000000U','-DCMFOC3_CLOCK_192M','-DCMFOC_HW_REV_31','-DCMFOC3_SENSORLESS_MODEL','-DCMFOC3_KINCO','-DXCP_CUSTOM_PLATFORM','-DEXTMODE_DISABLE_ARGS_PROCESSING','-DEXTMODE_DISABLEPRINTF','-DON_TARGET_WAIT_FOR_START=1','-DXCP_SERIAL_HEADER_FORMAT=4','-DXCP_SERIAL_TAIL_FORMAT=2')
 if($NoDrive){$base+='-DCM31_NO_DRIVE';Write-Host 'NO DRIVE: GPIO low, bridge enable compiled out'}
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
 $sources+=@($top.sources + $foc.sources + $m2.sources + $s1.sources + $s2.sources + $readIO.sources + $writeIO.sources | Where-Object {(Split-Path $_ -Leaf) -notin 'ert_main.c','xcp_platform_default.c','rtiostream_serial.c','rt_main.c'})
 $seen=@{}
 $objects=foreach($src in $sources){
    $leaf=Split-Path $src -Leaf
    if($seen[$leaf]){throw "Duplicate source $leaf"}
    $seen[$leaf]=$true
    $obj="$out/obj/$leaf.o"
    $meta=if($leaf -eq "CM31_Read.c"){$readIO}elseif($leaf -eq "CM31_Write.c"){$writeIO}elseif($leaf -eq "CM31_M1_SMO.c"){$s1}elseif($leaf -eq "CM31_M2_SMO.c"){$s2}elseif ($leaf -in 'CM31_M2_FOC.c','load_axis.c'){$m2}elseif ($leaf -in 'CM31_M1_FOC.c','axis.c'){$foc}else{$top}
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
 foreach($variant in 'ABZ','SMO'){
    $modelDir="support/$variant"
    $kit=@{tag="LOCAL-DUAL";noDrive=[bool]$NoDrive;checksum=$checksum;
       library=(Get-FileHash CMFOC31_lib.slx).Hash.ToLowerInvariant()
       slx=(Get-FileHash "Examples/$variant/CM31_M1_XCP.slx").Hash.ToLowerInvariant()
       hex=(Get-FileHash "$out/CM31_M1_XCP.hex").Hash.ToLowerInvariant()
       elf=(Get-FileHash $elf).Hash.ToLowerInvariant()
       config=(Get-FileHash "$modelDir/build/config.json").Hash.ToLowerInvariant()}
    $kit | ConvertTo-Json | Set-Content "$out/$variant.json" -Encoding ascii
 }
 Get-FileHash -LiteralPath "$out/CM31_M1_XCP.hex"
}finally{Pop-Location}
