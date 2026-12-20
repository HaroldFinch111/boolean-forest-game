$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
& wsl.exe -d Ubuntu -- bash scripts/vivado.sh
if ($LASTEXITCODE -ne 0) { throw "Vivado exited with code $LASTEXITCODE" }
