$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
$outputDirectory = 'outputs/bitstream_fix'
$timing = Get-Content -LiteralPath "$outputDirectory/timing.rpt" -Raw
$summary = [regex]::Match($timing, '(?m)^\s+(-?\d+\.\d+)\s+(-?\d+\.\d+)\s+\d+\s+\d+\s+(-?\d+\.\d+)\s+(-?\d+\.\d+)\s+\d+\s+\d+\s+(-?\d+\.\d+)\s+')
if (-not $summary.Success) { throw 'Timing summary not found' }
$culture = [System.Globalization.CultureInfo]::InvariantCulture
$wns = [double]::Parse($summary.Groups[1].Value, $culture)
$whs = [double]::Parse($summary.Groups[3].Value, $culture)
$tns = [double]::Parse($summary.Groups[2].Value, $culture)
$ths = [double]::Parse($summary.Groups[4].Value, $culture)
$wpws = [double]::Parse($summary.Groups[5].Value, $culture)
if ($wns -lt 0 -or $whs -lt 0 -or $wpws -lt 0 -or $tns -ne 0 -or $ths -ne 0) {
    throw 'Timing requirements failed'
}
foreach ($report in @('drc', 'methodology')) {
    if ((Get-Content -LiteralPath "$outputDirectory/$report.rpt" -Raw) -notmatch 'Checks found:\s+0') {
        throw "$report contains violations"
    }
}
foreach ($project in @('game')) {
    [xml]$configuration = Get-Content -LiteralPath "$project/andigan.xpr" -Raw -Encoding UTF8
    $sources = $configuration.Project.FileSets.FileSet | Where-Object Name -eq 'sources_1'
    $top = $sources.Config.Option | Where-Object Name -eq 'TopModule'
    if ($top.Val -ne 'boolean_top') { throw "Wrong top in $project" }
    $sim = $configuration.Project.FileSets.FileSet | Where-Object Name -eq 'sim_1'
    if (($sim.Config.Option | Where-Object Name -eq 'TopModule').Val -ne 'tb_game') { throw 'Wrong testbench' }
    foreach ($set in @($sources,$sim)) {
        if (!($set.File.Path -match '/rtl/player_sprite.v$')) { throw "Missing sprite in $($set.Name)" }
    }
    if ((Get-Content -LiteralPath "$project/andigan.xpr" -Raw) -notmatch 'constraints/boolean.xdc') {
        throw "Missing XDC in $project"
    }
}
$bit = Get-Item -LiteralPath "$outputDirectory/boolean_top.bit"
$hash = (Get-FileHash -LiteralPath $bit.FullName -Algorithm SHA256).Hash
if ((Get-FileHash -LiteralPath 'game/andigan.runs/impl_1/boolean_top.bit' -Algorithm SHA256).Hash -ne $hash) {
    throw 'Delivery bitstream differs from current build'
}
$buildLog = Get-Content -LiteralPath 'game/andigan.runs/impl_1/runme.log' -Raw
if ($buildLog -notmatch 'Bitgen Completed Successfully') { throw 'Bitgen success missing' }
Copy-Item -LiteralPath 'game/andigan.runs/impl_1/runme.log' -Destination "$outputDirectory/implementation.log" -Force
Copy-Item -LiteralPath 'game/andigan.runs/synth_1/runme.log' -Destination "$outputDirectory/synthesis.log" -Force
$inputs = @('rtl/boolean_top.v', 'rtl/controls.v', 'rtl/video_timing.v', 'rtl/game.v',
    'rtl/player_phys.v', 'rtl/map_rom.v', 'rtl/render.v', 'rtl/player_sprite.v', 'sim/tb_game.sv', 'constraints/boolean.xdc')
$inputs += Get-ChildItem -LiteralPath 'ip/hdmi_tx_1.0/hdl' -Filter '*.v' -File |
    ForEach-Object { 'ip/hdmi_tx_1.0/hdl/' + $_.Name }
$transcript = 'outputs/game/sim_1.simulate.log'
$simLog = Get-Content -LiteralPath $transcript -Raw
if ($simLog -notmatch '(?m)^TEST_PASS\s*$' -or $simLog -notmatch '(?m)^LEVEL1_ROUTE_PASS\s*$' -or
    $simLog -match '(?im)^(fatal|error):' -or $simLog -notmatch 'xsim v2025\.2\.1') { throw 'XSim regression failed' }
$endTime = [regex]::Match($simLog, '\$finish called at time\s*:\s*(\d+ ns)').Groups[1].Value
if (!$endTime) { throw 'Missing XSim finish time' }
foreach ($inputFile in $inputs) {
    $modified = (Get-Item -LiteralPath $inputFile).LastWriteTimeUtc
    if ($inputFile -notlike 'sim/*' -and $modified -gt $bit.LastWriteTimeUtc) { throw "Rebuild required for $inputFile" }
    if ($modified -gt (Get-Item $transcript).LastWriteTimeUtc) { throw "Rerun simulation for $inputFile" }
}
$noDelay = [regex]::Match($timing, 'There are (\d+) ports with no output delay specified')
if (!$noDelay.Success) { throw 'Output delay count missing' }
$ports = [int]$noDelay.Groups[1].Value
$usage = Get-Content 'game/andigan.runs/impl_1/boolean_top_utilization_placed.rpt' -Raw
function Get-ResourceUsage([string]$label) {
    $row = [regex]::Match($usage, "(?m)^\|\s*$label\*?\s*\|\s*(\d+)\s*\|")
    if (!$row.Success) { throw "Missing utilization row $label" }
    return [int]$row.Groups[1].Value
}
$lut = Get-ResourceUsage 'Slice LUTs'
$regs = Get-ResourceUsage 'Slice Registers'
$bram = Get-ResourceUsage 'Block RAM Tile'
$dsp = Get-ResourceUsage 'DSPs'
$mmcm = Get-ResourceUsage 'MMCME2_ADV'
$manifest = [ordered]@{
    generated = (Get-Date).ToString('o')
    tool = 'WSL Ubuntu Vivado 2025.2.1'
    part = 'xc7s50csga324-1'
    top = 'boolean_top'
    bitstream = [ordered]@{ path = 'outputs/bitstream_fix/boolean_top.bit'; bytes = $bit.Length; sha256 = $hash }
    timing = [ordered]@{ wns_ns = $wns; whs_ns = $whs; tns_ns = $tns; ths_ns = $ths; wpws_ns = $wpws; external_outputs_without_delay = $ports }
    drc_violations = 0
    methodology_violations = 0
    utilization = [ordered]@{lut=$lut; registers=$regs; bram=$bram; dsp=$dsp; mmcm=$mmcm}
    xsim_rerun = $true
    xsim = [ordered]@{result='TEST_PASS'; route='LEVEL1_ROUTE_PASS'; finish=$endTime; log=$transcript; sha256=(Get-FileHash $transcript).Hash}
    board_programmed = $false
    sources = @($inputs | ForEach-Object { [ordered]@{ path = $_; sha256 = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash } })
}
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$outputDirectory/manifest.json" -Encoding UTF8
$report = @"
# 并肩通关 · 关卡 1 验证记录

主工程 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game，器件 xc7s50csga324-1。使用 WSL Ubuntu 中的 Vivado 2025.2.1 批处理和独立 XSim 完整编译。

## 功能验证

- XSim 输出 LEVEL1_ROUTE_PASS 和 TEST_PASS，结束时间 $endTime。日志和波形在 outputs/game/sim_1.simulate.log 与 outputs/game/sim_1.wdb。
- 从选关和默认出生位置开始，蓝方先跳过尖刺、推箱到按钮、翻过箱子到出口，红方再独立到达。该路线仅驱动游戏按键，不写内部坐标，不需要叠站。
- 其他定向测试单独验证 PS/2 扫描码与错误帧、菜单、精灵、实体碰撞与叠站、平台上下表面、实时按钮、尖刺、重开、胜负和超时。截图来自 RTL 像素输出。

## 实现结果

- 布局后占用 $lut 个 LUT、$regs 个寄存器、$bram 块 BRAM、$dsp 个 DSP、$mmcm 个 MMCM。
- 已约束路径 WNS $wns ns、WHS $whs ns、TNS $tns ns、THS $ths ns、WPWS $wpws ns。DRC 与方法学报告均为 0 项。
- 比特流 outputs/bitstream_fix/boolean_top.bit 共 $($bit.Length) 字节，SHA-256 为 $hash。
- 原始报告、综合和实现日志、文件清单在 outputs/bitstream_fix。交付包在根目录额外提供同一文件 boolean_top.bit。

时序报告列出 $ports 个未指定输出延迟的端口。未验证板外时序，未烧录实板。HDMI 显示、PS/2 电气连接、操作延迟和计时精度需要实测。
"@
$report | Set-Content -LiteralPath "$outputDirectory/report.md" -Encoding UTF8
$report | Set-Content -LiteralPath 'outputs/game/report.md' -Encoding UTF8
Write-Output "DELIVERY_VERIFIED $hash"
