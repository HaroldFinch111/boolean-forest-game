# 并肩通关 · Boolean 上板与验收

本机使用 Ubuntu WSL 中的 Vivado 2025.2.1，器件为 xc7s50csga324-1。完整工程为 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game。

## 比特流失败后的正确入口

2026 年 12 月 17 日排查发现，旧 vivado/andigan.xpr 使用 static_level_top 且未加载 XDC，引发 NSTD-1、UCIO-1。请关闭旧窗口且不要保存过期配置，再按下节命令打开 game/andigan.xpr。Sources 中顶层应为 boolean_top，Constraints 中应有 boolean.xdc。请勿降低 DRC 严重等级来绕过管脚检查。

旧 vivado/andigan.xpr 也已补齐板级 HDL、HDMI HDL 和 boolean.xdc，顶层改为 boolean_top，仿真顶层改为 tb_game，并移除了旧静态设计的增量综合检查点。仍建议统一使用 game/andigan.xpr，避免混淆。原配置备份在 outputs/bitstream_fix/legacy_before_repair.xpr。

本次已实际完成综合、布局布线和比特流生成。可直接使用 outputs/bitstream_fix/boolean_top.bit，检查结果见 outputs/bitstream_fix/report.md，源码和比特流交付包为 Boolean-Game.zip。无需为了取得可烧录文件再次构建。交付包中的工程文件使用相对路径，解压后可打开 game/andigan.xpr。包内未包含运行缓存，重新构建仍按下述步骤执行。

批量重建可在本目录的 PowerShell 中执行以下命令。脚本禁用旧增量综合检查点，以单任务运行综合和实现，并检查完成状态及 DRC，成功后将比特流和报告放入 outputs/bitstream_fix。

```powershell
wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/build.tcl
```

同一工程只能由一个 Vivado 实例修改和构建。批量重建期间请先关闭打开 game/andigan.xpr 的 GUI 窗口。

## 打开和仿真

在 Windows PowerShell 中执行以下两行。脚本选择 WSL 内的 Vivado 和对应动态库，打开 GUI，无需 sudo。

也可在本目录的 PowerShell 中执行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\打开游戏工程.ps1'`。构建脚本入口为 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\重新生成比特流.ps1'`，重建时请关闭同一工程的 GUI。此参数仅用于当前 PowerShell 进程，不修改系统执行策略。

```powershell
Set-Location -LiteralPath 'C:\Users\nosta\Desktop\BooleanGame'
wsl.exe -d Ubuntu -- bash scripts/vivado.sh
```

1. 在 Sources 的 Simulation Sources 中确认 sim_1 顶层为 tb_game。
2. 点击 Flow Navigator → Simulation → Run Simulation → Run Behavioral Simulation，再点击 Run All。
3. 等待 Tcl Console 打印 TEST_PASS。回归覆盖菜单、键盘扫描码、人物精灵、碰撞、实心平台、推箱、压力按钮、尖刺、通关和 90 秒倒计时。
4. 若修改 RTL，点击 Generate Bitstream，允许依次运行综合和实现。当前工程的生成路径为 game/andigan.runs/impl_1/boolean_top.bit。
5. 解压交付包后可直接打开 game/andigan.xpr。如果使用仅含源码的目录且还没有该工程文件，先执行下面的命令，再运行上方的 GUI 命令。脚本不覆盖已有工程。

```powershell
wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/create.tcl
```

## 上板

1. 断电接 HDMI。第一轮只用板载开关，先不接键盘。将 SW0 至 SW5、SW15 置低，再连接 USB 编程口供电。
2. 每次连接板卡前在 Windows PowerShell 运行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\nosta\Desktop\BooleanGame\连接Boolean板卡.ps1"`，使 USB/JTAG 附加到 WSL 并启动硬件服务器。随后打开 Hardware Manager → Open Target → Auto Connect。保持 WSL 运行，避免 USB 附加断开。
3. 确认目标为 XC7S50 后，右键 Program Device，选择 boolean_top.bit，点击 Program。此步骤加载至 FPGA，断电后需重新加载。
4. SW15 切到高电平应有八色条。切回低电平，初始画面应显示三项选关菜单。按数字键 `1` 并回车进入关卡 1。
5. 使用键盘时将 SW0–SW5 置低。任一动作开始计时，跳跃须先松开才能再次起跳。玩家可相互阻挡或叠站，行走速度为每帧 3 像素。

| 角色 | 向左 | 向右 | 跳跃 |
| --- | --- | --- | --- |
| 红 | A / SW0 | D / SW1 | W / SW2 |
| 蓝 | J / SW3 | L / SW4 | I / SW5 |

6. 推动场景中的箱子压住终点前的压力按钮，门打开后让一名玩家先通过，箱子留在按钮上维持门开启，再让队友通过。两人必须同帧进入出口才显示 WIN。
7. 走到红色尖刺，确认只有触刺者回出生点并短暂停顿。超时应显示 LOST。游戏中按 BTN0 重开关卡，胜负画面按 BTN0 回选关菜单。
8. 接键盘前断电。按 README 接开漏双向电平转换器，两侧上拉并共地。Pmod B 的 1、2 脚只接低压侧。严禁将 5 V 接入 FPGA 引脚。
9. 实板记录显示器型号、连续运行稳定性、刷新率、输入延迟、90 秒误差并录制通关。HDMI 与 PS/2 实物表现仍需上板确认。

## 设计取舍

- 100 MHz 经一个 MMCM 生成同相 25 MHz 和 125 MHz。使用官方 IP 包中的四个原始 HDL 文件，未导入 BlackBoard 示例约束。
- 每帧在消隐开始时启动两名角色逐像素交替移动，以每拍至多一像素先横后纵更新。水平速度为 3 像素/帧。倒计时按每帧 420000 个像素时钟累计，理论刷新率 59.524 Hz，约 90 秒结束。
- 实心平台只阻挡从上方落下，不阻挡向上穿过。玩家互相阻挡，箱子可横向推动并受地图支撑。压力按钮由任一玩家或箱子实时按压，释放后门关闭。
- XSim 回归覆盖新增菜单、键位、精灵颜色与镜像、箱子、按钮、实体碰撞，以及旧版尖刺/胜利/倒计时规则。行为仿真不替代实板显示与键盘电气验收。

## 官方依据

[Boolean 产品页](https://www.realdigital.org/hardware/boolean) 提供[原理图](https://www.realdigital.org/downloads/63f9a8205ebd9c2e8c2d265ad25097dc.pdf)及[约束原件](https://www.realdigital.org/downloads/8d5c167add28c014173edcf51db78bb9.txt)，本地为 sources/Boolean.pdf、sources/Boolean.txt。实际工程只使用 constraints/boolean.xdc。

[手册](https://www.realdigital.org/doc/02013cd17602c8af749f00561f88ae21)中的[扩展口图](https://www.realdigital.org/img/f12e7f625e1fb824f33b5953e8603bb6.svg)和原理图第 5、11 页给出 Pmod B 的连接。100 MHz 在 F14，BTN0 在 J2，Pmod B Pin 1 为 B15，Pin 2 为 A15。HDMI 时钟正负端为 R14/T14，数据 0、1、2 分别为 R15/T15、R16/R17、N15/P16，使用 TMDS_33。

[官方 HDMI 说明](https://www.realdigital.org/doc/715356000ec89fbfd26a44cd2444659b)和[IP 原包](https://www.realdigital.org/downloads/f61d342e68f314e5900b476e8396af6c.zip)对应 ip/hdmi_tx_1.0。版权声明和许可保留在 HDL 文件头。资源、时序和验证范围见 outputs/game/report.md。



