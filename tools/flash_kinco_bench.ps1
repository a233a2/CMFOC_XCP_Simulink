# Compatibility entry for legacy bench documentation.
param([Parameter(Mandatory)][string]$OpenOcdRoot,[Parameter(Mandatory)][string]$Hex,
      [Parameter(Mandatory)][string]$Expected)
& "$PSScriptRoot/flash_abz_drive.ps1" @PSBoundParameters
