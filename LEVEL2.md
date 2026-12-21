# 第 2 关 · 双人神庙

开发基线为 `f514c8b`。从 `game/andigan.xpr` 打开，板级顶层仍为 `boolean_top`。本关使用独立的 640×480 布局。旧说明中第 2 关的 COMING SOON 仅适用于旧版。

![游戏开始](outputs/game/level2.png)

## 通关路线

1. 按 2 再按 Enter。红方用 A、D、W，蓝方用 ←、→、↑。任一动作开始计时。游戏中 Enter 暂停或继续，BTN0 重开，胜负后 BTN0 返回选关。
2. 左下起步。火娃可走过火池，水娃可走过水池。跳过异色池，在右侧缺口向上跳，再向左折返。绿色毒液对两人都致命。七颗宝石按颜色收集，左上角对应标记变亮，宝石数量不限制出口。
3. 落地碰到黄色拉杆后，左侧黄台持续往返，端点各等 40 帧。两人可分批或一起上台。平台即将下降时请在井道外等待，平台下方有人时会停止下降。
4. 一人站到右侧紫台上，另一人压下中层踏板。乘客到达上层后先离台，避开上层踏板。下方队友松开踏板，等待紫台回到底部再登台，上方队友踩住上层踏板接应。
5. 可将石箱向右推下台阶压住上层踏板。若这样做得太早，从箱子右侧推回即可让紫台下降。箱子可以垫脚，完整通关不要求推箱。
6. 两人从上层向左，越过石箱后通过左侧缺口跳上顶层，再向右进入各自的门。先到者需留在门内等队友。

![紫台接应](outputs/game/level2_lift.png)
![两人到达出口](outputs/game/level2_win.png)

## 工程接入

| 文件 | 职责 |
| --- | --- |
| `rtl/boolean_top.v` | 原时钟、视频时序、输入译码和 HDMI 不变。用 game_scene 组合原有游戏与本关，将选中的 RGB 和秒数接回原输出 |
| `rtl/level2.v` | game_scene 仅在菜单选中 2 并收到 Enter 上升沿时接管输入。胜负后 BTN0 清除本关并回原菜单。temple 内部处理物理、机关、状态、计时和收集 |
| `rtl/level2_map.vh` | 初始位置、地形、液面、机关坐标和宝石位置。物理与渲染共用矩形及地形查询 |
| `rtl/level2_view.v` | temple_view 和 temple_sprite 负责神庙、角色、机关和 HUD |
| `sim/tb_level2.sv` | PS/2 串行按键通关、定向测试及逐像素截图 |
| `game/andigan.xpr`、`scripts/create.tcl`、`scripts/register_simsets.tcl` | 添加本关源码、头文件和 sim_level2 仿真集。原默认仿真顶层仍为 tb_game |
| `scripts/run_xsim.sh`、`scripts/run_level2_xsim.sh` | 原测试完成后追加第二关测试，支持 --preview |
| `scripts/build.tcl`、`scripts/finalize_delivery.ps1`、`scripts/package.ps1` | 构建哈希覆盖地图头文件，交付清单包含新源码、测试、预览和日志 |

直接单独实例化旧 game 时仍保留原占位逻辑。三关集成入口是 game_scene。第 1、3 关原始模块、端口与既有测试保持不变。

## 物理约定

- 每次垂直消隐开始推进一帧。两人按同一组运算逐像素处理，先横后纵，横向每帧 3 像素，纵向最多 8 像素。角色为 16×16。地形用矩形阶梯实现，液池以可见亮色表面为接触面。
- 左右升降台各跨 112 像素，每帧移动 1 像素。普通起跳约 85 像素，加一名队友的站高约 101 像素。只允许实际有支撑的队友提供叠站起跳点。上下行均先检查乘客、队友、平台目标与地形是否相交。
- 黄色拉杆为单次启动，重复触发无效。紫台由两块踏板按逻辑或控制，无额外屏障。石箱宽高 24 像素，每帧最多下落 2 像素，水平止挡留出两侧操作空间。正常路线无法将箱子推入出生区或池中。越界、落入液池时，原位空闲后复位。
- 死亡者回固定出生点，存活者位置保留。若队友恰好占住出生点，可先分离，之后恢复互挡。死亡停顿 30 帧，计时继续。主动暂停会等待当前物理帧提交并冻结计时、动画和机关。
- 倒计时从 90 秒开始，按每帧 420000 个 25 MHz 像素时钟累计。重开及超时清除收集进度。

## 复验

在工程根目录使用 PowerShell 运行以下命令。完整构建时请避免让另一个 Vivado 实例同时写入同一份工程。

```powershell
wsl.exe -d Ubuntu -- bash scripts/run_level2_xsim.sh --preview
wsl.exe -d Ubuntu -- bash scripts/run_xsim.sh --preview
wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/build.tcl
```

完整回放从开机选关开始，经过 PS/2 接收器和原键盘译码器，使用缩短的仿真帧间隔。两人均乘坐两台升降台，踏板接应后到达双门，2691 帧通关，剩余 45 秒。回放不写入坐标。之后的定向测试使用受控坐标和状态检查六种液体接触、重生、箱子、防夹、普通跳跃和叠站绕行、错误门、暂停及超时。它们覆盖指定场景，没有穷举所有组合。

本次隔离构建的本地比特流为 `outputs/level2/boolean_top.bit`。原 `outputs/bitstream_fix` 仍保留旧基线。自行运行上方标准构建命令会将新产物写到标准输出目录 `outputs/bitstream_fix`。比特流、原始日志和波形仅在本机保留。

## 本次验证结果

WSL Ubuntu 下 Vivado 2025.2.1 完成综合、布局布线和比特流生成。已约束路径 WNS 9.699 ns、WHS 0.117 ns，TNS 和 THS 均为 0。DRC 及方法学违规均为 0。布局后使用 8683 个 LUT、880 个寄存器、1 个 MMCM，BRAM 和 DSP 用量为 0。见 [构建清单](outputs/level2/manifest.json)。

六组 XSim 回归均出现预期通过标记。原有菜单、第一关和第三关的九张 PNG 与基线逐字节一致。原有测试台未改动。第 2 关的日志为 `outputs/game/level2.simulate.log`，波形为 `outputs/game/level2.wdb`。本次未烧录实板，13 个输出端口仍未指定输出延迟。HDMI 显示、真实键盘多键冲突、操作手感和板外时序尚待实测。
