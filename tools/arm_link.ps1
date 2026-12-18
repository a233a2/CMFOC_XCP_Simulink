# Shared link stage. Called from build.ps1 and project.ps1.
 $flags=@('-mcpu=cortex-m33','-mthumb','-mfpu=fpv5-sp-d16','-mfloat-abi=hard')
 $base=$flags+@('-O2','-fno-math-errno','-gdwarf-4','-ffunction-sections','-fdata-sections','-DGD32F527','-DHXTAL_VALUE=8000000U','-DCMFOC3_CLOCK_192M','-DCMFOC_HW_REV_31','-DCMFOC3_SENSORLESS_MODEL','-DCMFOC3_KINCO','-DXCP_CUSTOM_PLATFORM','-DEXTMODE_DISABLE_ARGS_PROCESSING','-DEXTMODE_DISABLEPRINTF','-DON_TARGET_WAIT_FOR_START=1','-DXCP_SERIAL_HEADER_FORMAT=4','-DXCP_SERIAL_TAIL_FORMAT=2')
 if($NoDrive){$base+='-DCM31_NO_DRIVE';Write-Host 'NO DRIVE: GPIO low, bridge enable compiled out'}
 $base+=@($includes | ForEach-Object {"-I$_"})
 # Keep DWARF variables for XCP, but avoid embedding local project and MATLAB paths.
 $extern=$top.includes | Where-Object {$_ -match '[\\/]extern[\\/]include$'} | Select-Object -First 1
 $roots=@{project=(Split-Path $PSScriptRoot);toolchain=(Resolve-Path $GccRoot).Path}
 if($extern){$roots.matlab=Split-Path (Split-Path $extern)}
 foreach($key in $roots.Keys){
    $dir=$roots[$key]
    $base+=@("-fdebug-prefix-map=$dir=$key","-fdebug-prefix-map=$($dir.Replace('\','/'))=$key")
 }
 $sources=@(Get-ChildItem firmware,firmware/bsp,firmware/Startup -File | Where-Object {$_.Extension -in '.c','.S'} | ForEach-Object {$_.FullName})
 if($ProjectMode){
    $sources=@($sources|Where-Object {(Split-Path $_ -Leaf) -ne 'axis.c'})
    $sources+=(Resolve-Path 'firmware/project/task.c').Path
    $base+='-DCM31_PROJECT'
 }
 $sources+=@('adc','dbg','exti','fwdgt','gpio','misc','rcu','syscfg','timer'| ForEach-Object {"firmware/Drivers/GD32F527/Source/gd32f527_$_.c"})
 $sources+=@(@($top.sources) + $moreSources | Where-Object {(Split-Path $_ -Leaf) -notin 'ert_main.c','xcp_platform_default.c','rtiostream_serial.c','rt_main.c'})
 $seen=@{}
 $objects=foreach($src in $sources){
    $leaf=Split-Path $src -Leaf
    if($seen[$leaf]){throw "Duplicate source $leaf"}
    $seen[$leaf]=$true
    $obj="$out/obj/$leaf.o"
    $meta=if($ProjectMode){if($leaf -like "CM31_Task*.c" -or $leaf -eq "task.c"){$task}else{$top}}elseif($leaf -eq "CM31_Read.c"){$readIO}elseif($leaf -eq "CM31_Write.c"){$writeIO}elseif($leaf -eq "CM31_M1_SMO.c"){$s1}elseif($leaf -eq "CM31_M2_SMO.c"){$s2}elseif ($leaf -in 'CM31_M2_FOC.c','load_axis.c'){$m2}elseif ($leaf -in 'CM31_M1_FOC.c','axis.c'){$foc}else{$top}
    $args1=$base+@($meta.defines | Where-Object {$_ -notmatch '^-D(ON_TARGET_WAIT_FOR_START|HAVESTDIO|XCP_EXTMODE_RUN_BACKGROUND_FLUSH)(=|$)'})
    $args1+=@($meta.includes | ForEach-Object {"-I$_"})
    if($leaf -like '*.c'){$args1+='-std=c11'}
    if($src -match '[\\/]firmware[\\/](bsp[\\/])?[^\\/]+\.c$'){$args1+=@('-Wall','-Wextra','-Werror')}
    & $cc @args1 -c $src -o $obj
    if($LASTEXITCODE){throw "Compile error $leaf"}
    $obj
 }
 if(!$seen['xcp_frame_serial.c']){throw 'Expected serial XCP'}
 $elf="$out/${ImageName}.elf"
 $link=$flags+@('-nostartfiles','--specs=nano.specs','--specs=nosys.specs','-Tfirmware/Linker/gd32f527xM_flash.ld','-Wl,--gc-sections','-Wl,--defsym=__stack_size=16384',"-Wl,-Map=$out/fw.map",'-Wl,--print-memory-usage')
 & $cc @link -o $elf @objects -lm
 if($LASTEXITCODE){throw 'Link error'}
 & $objcopy -O ihex $elf "$out/${ImageName}.hex"
 if($LASTEXITCODE){throw 'objcopy error'}
