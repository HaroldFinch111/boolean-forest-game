# 并肩通关 · 缓慢缩放、红蓝双门与方向键操作

主工程 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game，器件 xc7s50csga324-1。使用 WSL Ubuntu 中的 Vivado 2025.2.1 批处理和独立 XSim 完整编译。

## 功能验证

- XSim 输出 LEVEL1_KEYBOARD_ROUTE_PASS、LEVEL3_KEYBOARD_ROUTE_PASS、LEVEL1_ROUTE_PASS、LEVEL3_ROUTE_PASS 和 TEST_PASS，主回归结束时间 3911120 ns。日志和波形在 outputs/game/sim_1.simulate.log 与 outputs/game/sim_1.wdb。
- 从选关和默认出生位置开始，蓝方先跳过尖刺、推箱到按钮、翻过箱子到出口，红方再独立到达。该路线仅驱动游戏按键，不写内部坐标，不需要叠站。
- 第一关保留早期推箱开墙地图与紫橙夕阳背景，运动加入跳跃缓冲和离台宽容，统一更新猫耳角色。箱子或玩家压住原版按钮时开墙，释放后关墙，终点为右下角地面出口。
- 第三关同样从选关和出生点开始，仅驱动按键完成普通叠站、缓慢加号托举、登高台、缓慢减号恢复、升降台接人、红蓝双门和重开，不写内部坐标。第三关地面和升降台下停点为 y=448，高台和上停点为 y=344。
- 独立尺寸回归输出 RESIZE_REGRESSION_PASS。使用受控初始位置检查红蓝互换、16、18、20、22、24、26、28、30、32 像素的方形碰撞盒、逐步缩放锚点、托举和叠站缩小、长按稳定、侧向阻挡、同时按压、受阻自动恢复、途中反向、颜色门归属、空中不触发、平台底面、普通叠站高度、升降台防夹和双向载人。另有 3000 帧固定种子随机输入。日志和波形为 outputs/game/resize.simulate.log 与 outputs/game/resize.wdb。
- 像素回归输出 VISUAL_REGRESSION_PASS，检查两关无遮挡天空像素一致，以及两种颜色的各动作、朝向、动画帧在所有九档中间尺寸下的渲染映射。日志为 outputs/game/visual.simulate.log。
- menu、ready、level1、level1_wall_open、level3、level3_scaling、level3_grown 和 level3_lift 预览均由当前 RTL 像素输出重新生成。新增 CONTROLS_REGRESSION_PASS，使用真实串行帧检查方向键 E0/F0、同时按键、独立释放、连发、旧 J/L/I 屏蔽和奇校验错误后恢复。FEEL_REGRESSION_PASS 检查急停反向、落地缓冲、离台宽容和无空中二段跳。主仿真检查红蓝帧间短按及长按不自动连跳。完整 90 秒超时未在本次测试中重新验证。

## 操作与缩放规则

红方 A/D/W，蓝方 ←/→/↑，取消 J/L/I。保留水平 3 像素每帧、立即停步和下一帧反向。加入短按捕获、6 帧落地前跳跃输入缓冲和 4 帧离台宽容。跳跃按住不会自动连跳。

加减按钮由地面脚底中心接触设定目标，离开后继续到目标尺寸。每 3 帧改变 2 像素宽高，完整约 24 帧，约 0.4 秒。缩放以中心和脚底为锚点，并同步托举队友。受阻暂停，空间释放后自动继续。第三关不需要钥匙，红蓝角色同时到达各自门才通关。出口用脚底中心判断门区，大体型无需逐像素对齐门框。

## 实现结果

- 布局后占用 5618 个 LUT、633 个寄存器、0 块 BRAM、0 个 DSP、1 个 MMCM。
- 已约束路径 WNS 7.984 ns、WHS 0.114 ns、TNS 0 ns、THS 0 ns、WPWS 3 ns。DRC 与方法学报告均为 0 项。
- 比特流 outputs/bitstream_fix/boolean_top.bit 共 2192137 字节，SHA-256 为 2735A22EB2B12462BFAF48A64D8B4B0DD615854FB08DE713D716A02E4D579071。
- 原始报告、综合和实现日志、文件清单在 outputs/bitstream_fix。尺寸规则与验收范围见 LEVEL3_RESIZE.md，第一关历史回退依据见 LEVEL1_ROLLBACK.md。

时序报告列出 13 个未指定输出延迟的端口。未验证板外时序，未烧录实板。HDMI 显示、PS/2 电气连接、操作延迟和计时精度需要实测。
