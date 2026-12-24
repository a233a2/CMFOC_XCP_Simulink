$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot 'arm-gcc'
$tree=& "$PSScriptRoot/tree_hash.ps1" $root
if($tree -ne '20954217B33AD2B9F3612BAE7BD9761D53879929DB67F4A7AC10BDBE2E7702E9'){throw "Unexpected ARM toolchain: $tree"}
$cc=Join-Path $root 'bin/arm-none-eabi-gcc.exe'
if((& $cc -dumpfullversion) -ne '15.2.1'){throw 'Wrong GCC version'}
if((& $cc -mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard -print-multi-directory) -ne 'thumb/v8-m.main+fp/hard'){throw 'Wrong ABI'}
Write-Host "ARM GCC PASS | 15.2.1 | $tree"
