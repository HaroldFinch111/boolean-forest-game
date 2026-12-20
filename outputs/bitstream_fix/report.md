# 并肩通关 · 关卡 1 验证记录

主工程 game/andigan.xpr，设计顶层 boolean_top，仿真顶层 tb_game，器件 xc7s50csga324-1。使用 WSL Ubuntu 中的 Vivado 2025.2.1 批处理和独立 XSim 完整编译。

## 功能验证

- XSim 输出 LEVEL1_ROUTE_PASS 和 TEST_PASS，结束时间 312320 ns。日志和波形在 outputs/game/sim_1.simulate.log 与 outputs/game/sim_1.wdb。
- 从选关和默认出生位置开始，蓝方先跳过尖刺、推箱到按钮、翻过箱子到出口，红方再独立到达。该路线仅驱动游戏按键，不写内部坐标，不需要叠站。
- 其他定向测试单独验证 PS/2 扫描码与错误帧、菜单、精灵、实体碰撞与叠站、平台上下表面、实时按钮、尖刺、重开、胜负和超时。截图来自 RTL 像素输出。

## 实现结果

- 布局后占用 2267 个 LUT、462 个寄存器、0 块 BRAM、0 个 DSP、1 个 MMCM。
- 已约束路径 WNS 20.296 ns、WHS 0.09 ns、TNS 0 ns、THS 0 ns、WPWS 3 ns。DRC 与方法学报告均为 0 项。
- 比特流 outputs/bitstream_fix/boolean_top.bit 共 2192137 字节，SHA-256 为 0B74C99140D3D8B62FA160E972637D64DE4DACECBFFD6395536827ED47CEA23D。
- 原始报告、综合和实现日志、文件清单在 outputs/bitstream_fix。交付包在根目录额外提供同一文件 boolean_top.bit。

时序报告列出 13 个未指定输出延迟的端口。未验证板外时序，未烧录实板。HDMI 显示、PS/2 电气连接、操作延迟和计时精度需要实测。
