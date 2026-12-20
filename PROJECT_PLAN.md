# 并肩通关项目书

## 1. 项目概述

“并肩通关”是面向 Real Digital Boolean（Spartan-7 XC7S50）FPGA 板的双人合作闯关游戏。游戏通过 HDMI 输出 640×480 画面，通过 PS/2 键盘和板载拨码输入控制红、蓝两名角色。首个可玩关卡采用森林遗迹风格，核心玩法是双人实体碰撞、推箱和压力按钮协作。

## 2. 本阶段目标

- 完成可打开的 Vivado 2025.2.1 工程
- 完成关卡 1 的地图、渲染和双人运动逻辑
- 实现箱子压住压力按钮后开门
- 保留尖刺、出口、胜利、失败和倒计时流程
- 提供可重复运行的 XSim 回归测试
- 提供关卡预览图和源码发布包

## 3. 关卡设计

关卡 1 采用深绿色森林遗迹美术方向。场景包含外框石墙、多层错位平台、上下通道、藤蔓、萤火光点、火焰池、水池、箱子、压力按钮、门和顶部出口。路线经过底层机关区、中层平台和上层出口区，不是单一直线。

通关要求是将箱子推到压力按钮处，保持门开启，并让红蓝两名角色同时处于出口区域。叠站作为可用机制保留，但不作为通关必需条件。尖刺碰撞会让对应角色回到出生点，倒计时继续运行。

## 4. 操作方案

| 角色 | 左移 | 右移 | 跳跃 |
| --- | --- | --- | --- |
| 红色角色 | A / SW0 | D / SW1 | W / SW2 |
| 蓝色角色 | J / SW3 | L / SW4 | I / SW5 |

选关界面支持数字键 1、2、3 和回车。第 2、3 关显示 `COMING SOON` 后返回选关界面。游戏中 BTN0 重开当前关，胜负画面按 BTN0 返回选关界面。

## 5. RTL 模块

- `rtl/boolean_top.v`：板级顶层、时钟、HDMI 和输入连接
- `rtl/game.v`：状态机、双人实例、箱子、门、倒计时和通关规则
- `rtl/player_phys.v`：角色运动、重力、平台碰撞、角色互挡和推箱碰撞
- `rtl/map_rom.v`：关卡 tile 地图
- `rtl/render.v`：背景、石砖、平台、机关、角色和 HUD 渲染
- `rtl/player_sprite.v`：红蓝角色精灵、朝向和动作帧
- `rtl/controls.v`：PS/2 接收和键位映射
- `rtl/video_timing.v`：640×480 视频时序

## 6. 工具和构建

- Vivado 2025.2.1
- WSL Ubuntu
- 器件 `xc7s50csga324-1`
- 仿真器 XSim

仿真命令：

```powershell
wsl.exe -d Ubuntu -- bash scripts/run_xsim.sh --preview
```

Vivado 批量构建命令：

```powershell
wsl.exe -d Ubuntu -- bash scripts/vivado.sh vivado -mode batch -source scripts/build.tcl
```

工程入口：

```text
game/andigan.xpr
```

## 7. 验证结果

本阶段已完成：

- XSim 回归输出 `LEVEL1_ROUTE_PASS`
- XSim 回归输出 `TEST_PASS`
- Vivado 综合成功
- Vivado 实现成功
- DRC 0 errors
- 写入比特流成功
- 关卡预览生成成功

仓库默认不提交比特流和 Vivado 运行缓存。需要比特流时，可按构建命令重新生成。

## 8. 后续计划

1. 在实体 Boolean 板上确认 HDMI 显示稳定性
2. 使用 PS/2 键盘进行完整双人通关测试
3. 根据实机体验微调跳跃、速度和机关位置
4. 开发关卡 2 和关卡 3
5. 增加更多环境装饰和音效接口
