$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archivePath = Join-Path (Get-Location) 'Boolean-Game.zip'
& "$PSScriptRoot/finalize_delivery.ps1"
$manifest = Get-Content 'outputs/bitstream_fix/manifest.json' -Raw -Encoding UTF8 | ConvertFrom-Json
$temporaryPath = Join-Path (Get-Location) ("Boolean-Game." + [guid]::NewGuid() + ".zip")
$archive = [System.IO.Compression.ZipFile]::Open($temporaryPath, 'Create')
try {
    $files = @('.gitattributes','.gitignore','README.md','DEVELOPMENT.md','LEVEL1_ROLLBACK.md','LEVEL2.md','LEVEL3_RESIZE.md','项目开发日志.md','game/andigan.xpr','scripts/create.tcl','scripts/build.tcl',
        'scripts/vivado.sh','scripts/run_xsim.sh','scripts/verify_bitstream.tcl','scripts/finalize_delivery.ps1',
        'scripts/package.ps1','scripts/run_level2_xsim.sh','outputs/game/level2.png','outputs/game/level2_lift.png','outputs/game/level2_win.png','outputs/game/level2.simulate.log','scripts/run_resize_xsim.sh','scripts/register_simsets.tcl','打开游戏工程.ps1','重新生成比特流.ps1','连接Boolean板卡.ps1',
        'sources/Boolean.pdf','sources/Boolean.txt','ip/hdmi_tx_1.0/readme.md',
        'outputs/game/report.md','outputs/game/sim_1.simulate.log','outputs/game/sim_1.wdb',
        'outputs/game/menu.png','outputs/game/ready.png','outputs/game/level1.png',
        'outputs/game/level1_wall_open.png','outputs/game/level3.png',
        'outputs/game/level3_scaling.png','outputs/game/level3_grown.png','outputs/game/level3_lift.png','outputs/game/level3_resize_detail.png',
        'outputs/game/controls.simulate.log','outputs/game/feel.simulate.log','outputs/game/resize.simulate.log','outputs/game/resize.wdb','outputs/game/visual.simulate.log',
        'outputs/bitstream_fix/boolean_top.bit','outputs/bitstream_fix/build_sources.sha256')
    $files += $manifest.sources.path
    $files += Get-ChildItem -LiteralPath 'outputs/bitstream_fix' -File |
        Where-Object { $_.Extension -in @('.rpt','.md','.json','.log') } |
        ForEach-Object { 'outputs/bitstream_fix/' + $_.Name }
    foreach ($file in $files) {
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,(Resolve-Path -LiteralPath $file).Path,$file) | Out-Null
    }
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,
        (Resolve-Path -LiteralPath $manifest.bitstream.path).Path,'boolean_top.bit') | Out-Null
    foreach ($file in Get-ChildItem -LiteralPath 'game/andigan.runs/impl_1' -Filter '*.rpt' -File) {
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$file.FullName,('reports/' + $file.Name)) | Out-Null
    }
} finally { $archive.Dispose() }
$archive = [System.IO.Compression.ZipFile]::OpenRead($temporaryPath)
try {
    $duplicates = @($archive.Entries | Group-Object FullName | Where-Object Count -gt 1)
    if ($duplicates.Count) { throw 'Duplicate archive entries' }
    foreach ($entry in $archive.Entries) {
        $source = $entry.FullName
        if ($source -eq 'boolean_top.bit') { $source = 'outputs/bitstream_fix/boolean_top.bit' }
        elseif ($source.StartsWith('reports/')) { $source = 'game/andigan.runs/impl_1/' + $entry.Name }
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing source $source" }
        $stream = $entry.Open()
        $hasher = [System.Security.Cryptography.SHA256]::Create()
        try {
            $archiveHash = ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-', '')
            if ($archiveHash -ne (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash) {
                throw "Archive content mismatch $source"
            }
        } finally { $stream.Dispose(); $hasher.Dispose() }
    }
    Write-Output "PACKAGE_VERIFIED $($archive.Entries.Count) files"
} finally { $archive.Dispose() }
Move-Item -LiteralPath $temporaryPath -Destination $archivePath -Force
Write-Output 'PACKAGE_UPDATED'
