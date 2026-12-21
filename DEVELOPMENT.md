# 并肩通关 · Boolean 上板与验收

本机使用 Ubuntu WSL 中的 Vivado 2025.2.1，器件为 xc7s50csga324-1。完整工程为 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game。

## 第一关完整回退

第一关按 2026 年 12 月 19 日首次完成推箱合作玩法时的本地开发记录恢复。原版地图、角色运动、紫橙夕阳渐变、三处平台、单处尖刺、黄色压力按钮、整面砖墙和地面双出口均已恢复。玩家或箱子压住按钮时开墙，释放后关墙。此前森林改版的多层地图、水火池、宝石和上层出口已从第一关移除。

按 `1` 和回车进入第一关。先走到左侧低平台右边再跳过尖刺，推动箱子到黄色按钮并留在按钮上，跳过箱子后穿过砖墙位置，两人在右下角出口汇合。红色 A/D/W，蓝色 ←/→/↑，BTN0 重开当前关。

预览为 `outputs/game/ready.png`、`outputs/game/level1.png` 和 `outputs/game/level1_wall_open.png`，均来自回退后 RTL。第一关及默认选关页恢复原版颜色，包括薄荷色平台和绿色开门指示。第三关的后续尺寸优化见下节，角色造型已在两关统一更新。

回退前的源码、测试、脚本、文档和预览备份在 `outputs/level1_rollback/before_rollback.zip`。回退依据与验证范围见 `LEVEL1_ROLLBACK.md`。

## 第三关开发状态

关卡 3 已接入选关、地图、角色物理、升降台、画面和 XSim 回归。操作方式与关卡 1 相同，红色使用 A/D/W，蓝色使用 ←/→/↑。按 `3` 并回车进入关卡 3。

- 使用同一套红蓝猫耳角色，普通 16×16，放大 32×32。背景与第一关逐像素对齐。
- 加号将踩下的角色放大，减号恢复正常，离开后保持。中心与脚底不动，队友同步托升或下降，完整变化约 0.4 秒，逐步检查完整碰撞盒，受阻时暂停，空间恢复后自动继续。离开按钮后继续到目标尺寸。
- 高台为 y=344，地面为 y=448。普通跳跃和普通叠站都不够，需先变大托举。
- 升降台下停点与地面齐平，上停点与高台齐平。按住高台开关时上升，离开后返回，乘客可在台上移动，防夹检测会阻止受阻的位移。
- 两名角色同时进入右侧各自颜色的门才胜利，无钥匙机关。BTN0 在游戏中重开本关，在胜负画面返回选关。

运行 `bash scripts/run_xsim.sh --preview` 会执行五个 testbench。第一关和第三关均有仅驱动按键、从出生点开始的完整通关测试，主仿真还检查红蓝短按与长按跳跃。tb_controls 通过 PS/2 串行帧验证扩展方向键、混合按键释放、连发、旧键位屏蔽及错误恢复。tb_feel 检查急停反向、空中禁止二段跳、落地缓冲和离台宽容。尺寸边界、升降台双向载人、3000 帧随机输入、两关背景和精灵等比例映射也有独立回归。规则、路线和覆盖范围见 `LEVEL3_RESIZE.md`。预览包括 `level3.png`、`level3_grown.png` 、`level3_scaling.png` 和 `level3_lift.png`。

截至本阶段，已完成 WSL Vivado 2025.2.1 XSim、综合、实现、DRC、时序和 bitstream 验证。最新版比特流位于 `outputs/bitstream_fix/boolean_top.bit`，验证记录见 `outputs/bitstream_fix/report.md`。实体板上的 HDMI、键盘和第三关路线仍需试玩确认。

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
Set-Location -LiteralPath 'C:\Users\nosta\Desktop\fpgagame'
wsl.exe -d Ubuntu -- bash scripts/vivado.sh
```

1. 在 Sources 的 Simulation Sources 中确认 sim_1 顶层为 tb_game。
2. 点击 Flow Navigator → Simulation → Run Simulation → Run Behavioral Simulation，再点击 Run All。
3. 等待 Tcl Console 打印 TEST_PASS。当前回归含第一关纯按键完整路线，输出 LEVEL1_KEYBOARD_ROUTE_PASS、LEVEL1_ROUTE_PASS、LEVEL3_ROUTE_PASS 和 TEST_PASS。主测试驱动解码后的游戏按键。sim_controls 单独检查 PS/2 串行接收，sim_feel 检查跳跃缓冲和离台宽容。完整 90 秒超时不属于本轮回归范围。
4. 若修改 RTL，点击 Generate Bitstream，允许依次运行综合和实现。当前工程的生成路径为 game/andigan.runs/impl_1/boolean_top.bit。
5. 解压交付包后可直接打开 game/andigan.xpr。如果使用仅含源码的目录且还没有该工程文件，先执行下面的命令，再运行上方的 GUI 命令。脚本不覆盖已有工程。

```powershell
wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/create.tcl
```

## 上板

1. 断电接 HDMI。第一轮只用板载开关，先不接键盘。将 SW0 至 SW5、SW15 置低，再连接 USB 编程口供电。
2. 每次连接板卡前在 Windows PowerShell 运行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\nosta\Desktop\fpgagame\连接Boolean板卡.ps1"`，使 USB/JTAG 附加到 WSL 并启动硬件服务器。随后打开 Hardware Manager → Open Target → Auto Connect。保持 WSL 运行，避免 USB 附加断开。
3. 确认目标为 XC7S50 后，右键 Program Device，选择 boolean_top.bit，点击 Program。此步骤加载至 FPGA，断电后需重新加载。
4. 初始画面应显示三项选关菜单。按数字键 `1` 并回车进入原版第一关，或按数字键 `3` 进入关卡 3。关卡 2 显示 `COMING SOON` 后回到选关页。当前板级版本已关闭 SW15 彩条测试输出。
5. 使用键盘时将 SW0–SW5 置低。任一动作开始计时，跳跃须先松开才能再次起跳。玩家可相互阻挡或叠站，行走速度为每帧 3 像素，松开立即停下，方向切换下一帧生效。跳跃加入 6 帧输入缓冲与 4 帧离台宽容，不自动连跳。

| 角色 | 向左 | 向右 | 跳跃 |
| --- | --- | --- | --- |
| 红 | A / SW0 | D / SW1 | W / SW2 |
| 蓝 | ← / SW3 | → / SW4 | ↑ / SW5 |

6. 推动场景中的箱子压住终点前的压力按钮，门打开后让一名玩家先通过，箱子留在按钮上维持门开启，再让队友通过。两人必须同帧进入出口才显示 WIN。
7. 走到红色尖刺，确认只有触刺者回出生点并短暂停顿。超时应显示 LOST。游戏中按 BTN0 重开关卡，胜负画面按 BTN0 回选关菜单。
8. 接键盘前断电。按 README 接开漏双向电平转换器，两侧上拉并共地。Pmod B 的 1、2 脚只接低压侧。严禁将 5 V 接入 FPGA 引脚。
9. 实板记录显示器型号、连续运行稳定性、刷新率、输入延迟、90 秒误差并录制通关。HDMI 与 PS/2 实物表现仍需上板确认。

## 设计取舍

- 100 MHz 经一个 MMCM 生成同相 25 MHz 和 125 MHz。使用官方 IP 包中的四个原始 HDL 文件，未导入 BlackBoard 示例约束。
- 每帧在消隐开始时启动两名角色逐像素交替移动，以每拍至多一像素先横后纵更新。水平速度为 3 像素/帧。倒计时按每帧 420000 个像素时钟累计，理论刷新率 59.524 Hz，约 90 秒结束。
- 第一关使用恢复的原版逐像素碰撞，平台上下均阻挡，玩家互挡并可叠站。箱子沿 y=424 的原版固定轨道移动，压力按钮由玩家或箱子实时按压。第三关由独立的双人同步物理模块处理缩放和角色碰撞。
- 当前 XSim 回归验证两关按键通关、压力开墙、第三关尺寸和升降台机关。行为仿真不替代实板显示与键盘电气验收。
- 关卡 3 的高台表面设在 y=344，地面和升降台下停点均为 y=448，留出 x=480–544 的升降井道。该间隙避免升降台上的角色被高台底面挡住。

## 官方依据

[Boolean 产品页](https://www.realdigital.org/hardware/boolean) 提供[原理图](https://www.realdigital.org/downloads/63f9a8205ebd9c2e8c2d265ad25097dc.pdf)及[约束原件](https://www.realdigital.org/downloads/8d5c167add28c014173edcf51db78bb9.txt)，本地为 sources/Boolean.pdf、sources/Boolean.txt。实际工程只使用 constraints/boolean.xdc。

[手册](https://www.realdigital.org/doc/02013cd17602c8af749f00561f88ae21)中的[扩展口图](https://www.realdigital.org/img/f12e7f625e1fb824f33b5953e8603bb6.svg)和原理图第 5、11 页给出 Pmod B 的连接。100 MHz 在 F14，BTN0 在 J2，Pmod B Pin 1 为 B15，Pin 2 为 A15。HDMI 时钟正负端为 R14/T14，数据 0、1、2 分别为 R15/T15、R16/R17、N15/P16，使用 TMDS_33。

[官方 HDMI 说明](https://www.realdigital.org/doc/715356000ec89fbfd26a44cd2444659b)和[IP 原包](https://www.realdigital.org/downloads/f61d342e68f314e5900b476e8396af6c.zip)对应 ip/hdmi_tx_1.0。版权声明和许可保留在 HDL 文件头。资源、时序和验证范围见 outputs/game/report.md。



