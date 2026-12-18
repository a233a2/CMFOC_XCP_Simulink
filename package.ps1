# Package a clean commit plus the original, pinned board binaries only.
param([string]$Version='2.0.0-beta.10')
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
    git archive --format=zip -o $file HEAD
    if($LASTEXITCODE){throw 'Archive failed'}
    $zip=[IO.Compression.ZipFile]::Open($file,'Update')
    try {
        foreach($rel in $files){
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Resolve-Path $rel).Path,$rel)
        }
    } finally {$zip.Dispose()}
    Get-FileHash -LiteralPath $file
} finally {Pop-Location}
