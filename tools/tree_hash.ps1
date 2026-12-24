param([string]$Root)
$ErrorActionPreference='Stop'
$rootPath=(Resolve-Path -LiteralPath $Root).Path
[string[]]$names=Get-ChildItem -LiteralPath $rootPath -Recurse -File -Force | ForEach-Object {
    [IO.Path]::GetRelativePath($rootPath,$_.FullName).Replace('\','/')
}
[array]::Sort($names,[StringComparer]::Ordinal)
$lines=foreach($name in $names){
    $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes((Join-Path $rootPath $name))))
    "$digest  $name"
}
$tree=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(($lines -join "`n"))))
return $tree
