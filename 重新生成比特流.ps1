$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
& wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/build.tcl
if ($LASTEXITCODE -ne 0) { throw "Build failed with code $LASTEXITCODE" }
