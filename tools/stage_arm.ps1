# Maintainer only. Stage the C toolchain for Cortex-M33 FPv5 single / hard float.
param([Parameter(Mandatory)][string]$Source)
$ErrorActionPreference='Stop'
$dest=Join-Path $PSScriptRoot 'arm-gcc'
if(Test-Path $dest){throw 'Use a fresh staging folder'}
$version='15.2.1'
$multilib='thumb/v8-m.main+fp/hard'
$gcc="lib/gcc/arm-none-eabi/$version"
$exec="libexec/gcc/arm-none-eabi/$version"
function Copy-ArmComponent([string]$relative){
    $path=Join-Path $dest $relative
    New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
    Copy-Item -LiteralPath (Join-Path $Source $relative) -Destination $path -Recurse
}
foreach($name in 'gcc','ar','as','ld','objcopy','objdump','size','readelf','nm','ranlib'){
    Copy-ArmComponent "bin/arm-none-eabi-$name.exe"
}
foreach($item in 'manifest.txt','share/doc/arm-none-eabi','share/doc/gcc/Copying.html',
    'arm-none-eabi/bin','arm-none-eabi/include',"arm-none-eabi/lib/$multilib",
    "$gcc/include","$gcc/include-fixed","$gcc/$multilib",
    "$exec/cc1.exe","$exec/collect2.exe","$exec/liblto_plugin.dll","$exec/lto-wrapper.exe"){
    Copy-ArmComponent $item
}
Get-ChildItem "$Source/arm-none-eabi/lib" -File -Filter '*.specs' | ForEach-Object {Copy-ArmComponent "arm-none-eabi/lib/$($_.Name)"}
