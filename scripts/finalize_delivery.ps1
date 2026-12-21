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
    foreach ($pair in @(@('sim_resize','tb_resize'),@('sim_visual','tb_visual'),@('sim_controls','tb_controls'),@('sim_feel','tb_feel'),@('sim_level2','tb_level2'))) {
        $extra = $configuration.Project.FileSets.FileSet | Where-Object Name -eq $pair[0]
        if (!$extra -or ($extra.Config.Option | Where-Object Name -eq 'TopModule').Val -ne $pair[1]) {
            throw "Missing regression simset $($pair[0])"
        }
    }
    foreach ($set in @($sources,$sim)) {
        if (!($set.File.Path -match '/rtl/player_sprite.v$')) { throw "Missing sprite in $($set.Name)" }
    }
    if ((Get-Content -LiteralPath "$project/andigan.xpr" -Raw) -notmatch 'constraints/boolean.xdc') {
        throw "Missing XDC in $project"
    }
}
foreach ($record in Get-Content "$outputDirectory/build_sources.sha256") {
    if ($record -notmatch '^([a-f0-9]{64})  (.+)$') { throw 'Invalid build source record' }
    $expectedHash = $Matches[1]
    $sourcePath = $Matches[2]
    if ((Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash -ne $expectedHash) {
        throw "Build source mismatch $sourcePath"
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
    'rtl/player_phys.v', 'rtl/map_rom.v', 'rtl/render.v', 'rtl/player_sprite.v', 'rtl/static_level_top.v', 'rtl/render_static.v',
    'rtl/level2.v','rtl/level2_view.v','rtl/level2_map.vh','sim/tb_level2.sv','sim/tb_game.sv', 'sim/tb_resize.sv', 'sim/tb_visual.sv', 'sim/tb_controls.sv', 'sim/tb_feel.sv', 'constraints/boolean.xdc')
$inputs += Get-ChildItem -LiteralPath 'ip/hdmi_tx_1.0/hdl' -Filter '*.v' -File |
    ForEach-Object { 'ip/hdmi_tx_1.0/hdl/' + $_.Name }
$transcript = 'outputs/game/sim_1.simulate.log'
$simLog = Get-Content -LiteralPath $transcript -Raw
if ($simLog -notmatch '(?m)^TEST_PASS\s*$' -or $simLog -notmatch '(?m)^LEVEL1_ROUTE_PASS\s*$' -or
    $simLog -notmatch '(?m)^LEVEL1_KEYBOARD_ROUTE_PASS\s*$' -or
    $simLog -notmatch '(?m)^LEVEL3_ROUTE_PASS\s*$' -or
    $simLog -notmatch '(?m)^LEVEL3_KEYBOARD_ROUTE_PASS\s*$' -or
    $simLog -match '(?im)^(fatal|error):' -or $simLog -notmatch 'xsim v2025\.2\.1') { throw 'XSim regression failed' }
$endTime = [regex]::Match($simLog, '\$finish called at time\s*:\s*(\d+ ns)').Groups[1].Value
if (!$endTime) { throw 'Missing XSim finish time' }
$templeLog = Get-Content 'outputs/game/level2.simulate.log' -Raw
foreach ($mark in @('LEVEL2_KEYBOARD_ROUTE_PASS','LEVEL2_MECHANISMS_PASS','LEVEL2_TIMEOUT_PASS','TEST_PASS')) {
    if ($templeLog -notmatch "(?m)^$mark\s*$" -or $templeLog -match '(?im)^(fatal|error):') { throw "Level 2 regression failed: $mark" }
}
$resizeLog = Get-Content 'outputs/game/resize.simulate.log' -Raw
$visualLog = Get-Content 'outputs/game/visual.simulate.log' -Raw
if ($resizeLog -notmatch '(?m)^RESIZE_REGRESSION_PASS\s*$' -or $resizeLog -match '(?im)^(fatal|error):') {
    throw 'Resize regression failed'
}
if ($visualLog -notmatch '(?m)^VISUAL_REGRESSION_PASS\s*$' -or $visualLog -match '(?im)^(fatal|error):') {
    throw 'Visual regression failed'
}
foreach ($test in @('controls','feel')) {
    $log = Get-Content "outputs/game/$test.simulate.log" -Raw
    $marker = $test.ToUpperInvariant() + '_REGRESSION_PASS'
    if ($log -notmatch "(?m)^$marker\s*$" -or $log -match '(?im)^(fatal|error):') {
        throw "$test regression failed"
    }
    foreach ($source in @('rtl/controls.v','rtl/player_phys.v',"sim/tb_$test.sv")) {
        if ((Get-Item $source).LastWriteTimeUtc -gt (Get-Item "outputs/game/$test.simulate.log").LastWriteTimeUtc) {
            throw "Rerun $test regression for $source"
        }
    }
}
foreach ($inputFile in $inputs) {
    $modified = (Get-Item -LiteralPath $inputFile).LastWriteTimeUtc
    if ($inputFile -notlike 'sim/*' -and $modified -gt $bit.LastWriteTimeUtc) { throw "Rebuild required for $inputFile" }
    if ($modified -gt (Get-Item $transcript).LastWriteTimeUtc) { throw "Rerun simulation for $inputFile" }
    if ($inputFile -in @('rtl/player_phys.v','rtl/map_rom.v','sim/tb_resize.sv') -and
        $modified -gt (Get-Item 'outputs/game/resize.simulate.log').LastWriteTimeUtc) {
        throw "Rerun resize regression for $inputFile"
    }
    if ($inputFile -in @('rtl/render.v','rtl/player_sprite.v','rtl/map_rom.v','sim/tb_visual.sv') -and
        $modified -gt (Get-Item 'outputs/game/visual.simulate.log').LastWriteTimeUtc) {
        throw "Rerun visual regression for $inputFile"
    }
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
    xsim = [ordered]@{result='TEST_PASS'; route='LEVEL1_ROUTE_PASS'; keyboard_route='LEVEL1_KEYBOARD_ROUTE_PASS'; level3='LEVEL3_ROUTE_PASS'; level3_keyboard_route='LEVEL3_KEYBOARD_ROUTE_PASS'; finish=$endTime; log=$transcript; sha256=(Get-FileHash $transcript).Hash}
    level2 = [ordered]@{result='TEST_PASS'; log='outputs/game/level2.simulate.log'; sha256=(Get-FileHash outputs/game/level2.simulate.log).Hash}
    resize_regression = [ordered]@{result='RESIZE_REGRESSION_PASS'; random_frames=3000; seed='31ac57e9'; log='outputs/game/resize.simulate.log'; sha256=(Get-FileHash 'outputs/game/resize.simulate.log').Hash}
    visual_regression = [ordered]@{result='VISUAL_REGRESSION_PASS'; log='outputs/game/visual.simulate.log'; sha256=(Get-FileHash 'outputs/game/visual.simulate.log').Hash}
    controls_regression = [ordered]@{result='CONTROLS_REGRESSION_PASS'; log='outputs/game/controls.simulate.log'; sha256=(Get-FileHash 'outputs/game/controls.simulate.log').Hash}
    feel_regression = [ordered]@{result='FEEL_REGRESSION_PASS'; log='outputs/game/feel.simulate.log'; sha256=(Get-FileHash 'outputs/game/feel.simulate.log').Hash}
    gameplay = [ordered]@{resize_frames=24; size_step_pixels=2; size_step_interval_frames=3; jump_buffer_frames=6; coyote_frames=4; blue_keys='Left/Right/Up'; level3_exit='red and blue doors'}
    board_programmed = $false
    sources = @($inputs | ForEach-Object { [ordered]@{ path = $_; sha256 = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash } })
}
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$outputDirectory/manifest.json" -Encoding UTF8
$report = @"
# 并肩通关 · 缓慢缩放、红蓝双门与方向键操作

主工程 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game，器件 xc7s50csga324-1。使用 WSL Ubuntu 中的 Vivado 2025.2.1 批处理和独立 XSim 完整编译。

## 功能验证

- 第二关 PS/2 完整按键通关、机关、死亡、暂停、双门与 90 秒超时测试通过，见 outputs/game/level2.simulate.log。
- XSim 输出 LEVEL1_KEYBOARD_ROUTE_PASS、LEVEL3_KEYBOARD_ROUTE_PASS、LEVEL1_ROUTE_PASS、LEVEL3_ROUTE_PASS 和 TEST_PASS，主回归结束时间 $endTime。日志和波形在 outputs/game/sim_1.simulate.log 与 outputs/game/sim_1.wdb。
- 从选关和默认出生位置开始，蓝方先跳过尖刺、推箱到按钮、翻过箱子到出口，红方再独立到达。该路线仅驱动游戏按键，不写内部坐标，不需要叠站。
- 第一关保留早期推箱开墙地图与紫橙夕阳背景，运动加入跳跃缓冲和离台宽容，统一更新猫耳角色。箱子或玩家压住原版按钮时开墙，释放后关墙，终点为右下角地面出口。
- 第三关同样从选关和出生点开始，仅驱动按键完成普通叠站、缓慢加号托举、登高台、缓慢减号恢复、升降台接人、红蓝双门和重开，不写内部坐标。第三关地面和升降台下停点为 y=448，高台和上停点为 y=344。
- 独立尺寸回归输出 RESIZE_REGRESSION_PASS。使用受控初始位置检查红蓝互换、16、18、20、22、24、26、28、30、32 像素的方形碰撞盒、逐步缩放锚点、托举和叠站缩小、长按稳定、侧向阻挡、同时按压、受阻自动恢复、途中反向、颜色门归属、空中不触发、平台底面、普通叠站高度、升降台防夹和双向载人。另有 3000 帧固定种子随机输入。日志和波形为 outputs/game/resize.simulate.log 与 outputs/game/resize.wdb。
- 像素回归输出 VISUAL_REGRESSION_PASS，检查两关无遮挡天空像素一致，以及两种颜色的各动作、朝向、动画帧在所有九档中间尺寸下的渲染映射。日志为 outputs/game/visual.simulate.log。
- menu、ready、level1、level1_wall_open、level3、level3_scaling、level3_grown 和 level3_lift 预览均由当前 RTL 像素输出重新生成。新增 CONTROLS_REGRESSION_PASS，使用真实串行帧检查方向键 E0/F0、同时按键、独立释放、连发、旧 J/L/I 屏蔽和奇校验错误后恢复。FEEL_REGRESSION_PASS 检查急停反向、落地缓冲、离台宽容和无空中二段跳。主仿真检查红蓝帧间短按及长按不自动连跳。第一、三关完整 90 秒超时未在本次测试中重新验证。

## 操作与缩放规则

红方 A/D/W，蓝方 ←/→/↑，取消 J/L/I。保留水平 3 像素每帧、立即停步和下一帧反向。加入短按捕获、6 帧落地前跳跃输入缓冲和 4 帧离台宽容。跳跃按住不会自动连跳。

加减按钮由地面脚底中心接触设定目标，离开后继续到目标尺寸。每 3 帧改变 2 像素宽高，完整约 24 帧，约 0.4 秒。缩放以中心和脚底为锚点，并同步托举队友。受阻暂停，空间释放后自动继续。第三关不需要钥匙，红蓝角色同时到达各自门才通关。出口用脚底中心判断门区，大体型无需逐像素对齐门框。

## 实现结果

- 布局后占用 $lut 个 LUT、$regs 个寄存器、$bram 块 BRAM、$dsp 个 DSP、$mmcm 个 MMCM。
- 已约束路径 WNS $wns ns、WHS $whs ns、TNS $tns ns、THS $ths ns、WPWS $wpws ns。DRC 与方法学报告均为 0 项。
- 比特流 outputs/bitstream_fix/boolean_top.bit 共 $($bit.Length) 字节，SHA-256 为 $hash。
- 原始报告、综合和实现日志、文件清单在 outputs/bitstream_fix。尺寸规则与验收范围见 LEVEL3_RESIZE.md，第一关历史回退依据见 LEVEL1_ROLLBACK.md。

时序报告列出 $ports 个未指定输出延迟的端口。未验证板外时序，未烧录实板。HDMI 显示、PS/2 电气连接、操作延迟和计时精度需要实测。
"@
$report | Set-Content -LiteralPath "$outputDirectory/report.md" -Encoding UTF8
$report | Set-Content -LiteralPath 'outputs/game/report.md' -Encoding UTF8
Write-Output "DELIVERY_VERIFIED $hash"
