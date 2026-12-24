# Package a clean commit, verified board binaries and the pinned vendor distribution.
param([string]$Version='2.1.0-dev.8.1',[string]$OpenOcdRoot=(Join-Path $PSScriptRoot 'tools/openocd'))
$ErrorActionPreference='Stop'
if($Version -notmatch '^[0-9][0-9a-zA-Z.-]+$'){throw 'Bad version'}
Push-Location $PSScriptRoot
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $file=Join-Path $PSScriptRoot "build/CMFOC_Hardware_$Version.zip"
    if(Test-Path -LiteralPath $file){throw "File exists: $file"}
    $files=@()
    foreach($p in 'ABZ','SMO'){
        $dir="support/$p"
        $kit=git show "HEAD:$dir/release.json" | Out-String | ConvertFrom-Json
        foreach($ext in 'elf','hex'){
            $rel="build/firmware/CM31_M1_XCP.$ext"
            if((Get-FileHash -LiteralPath $rel).Hash -ne $kit.$ext){throw "Release-only binary required: $rel"}
            if($rel -notin $files){$files+=$rel}
        }
    }
    & "$PSScriptRoot/tools/check_openocd.ps1" -Root $OpenOcdRoot
    $vendor=(Resolve-Path -LiteralPath $OpenOcdRoot).Path
    $arm=Join-Path $PSScriptRoot 'tools/arm-gcc'
    & "$PSScriptRoot/tools/check_arm.ps1"
    git archive --format=zip -o $file HEAD
    if($LASTEXITCODE){throw 'Archive failed'}
    $zip=[IO.Compression.ZipFile]::Open($file,'Update')
    try {
        foreach($item in Get-ChildItem -LiteralPath $arm -File -Force -Recurse){
            $entry='tools/arm-gcc/'+[IO.Path]::GetRelativePath($arm,$item.FullName).Replace('\','/')
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$item.FullName,$entry)
        }
        foreach($item in Get-ChildItem -LiteralPath $vendor -File -Force -Recurse){
            $entry='tools/openocd/'+[IO.Path]::GetRelativePath($vendor,$item.FullName).Replace('\','/')
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$item.FullName,$entry)
        }
        foreach($rel in $files){
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Resolve-Path $rel).Path,$rel)
        }
    } finally {$zip.Dispose()}
    Get-FileHash -LiteralPath $file
} finally {Pop-Location}
