# 开发进度

## 当前里程碑

已在 WSL 的 Vivado 2025.2.1 中建立 Boolean XC7S50-CSGA324-1 工程，并完成首阶段静态关卡视频核心：

- 640×480 活动区，800×525 总时序，约 25 MHz 像素时钟输入。
- 20×15、32×32 tile 地图及空地、实心地面、平台、尖刺、拉杆、门和出口的基础绘制。
- 橙色和蓝色玩家占位图形。
- 行场同步、活动区和整帧使能信号。
- Vivado 仿真 testbench 源码。

工程文件位于 `vivado/andigan.xpr`，RTL 位于 `rtl/`，仿真源位于 `sim/`。

## 验证结果

- Vivado 2025.2.1 对目标器件 `xc7s50csga324-1` 完成综合，0 errors、0 critical warnings、0 warnings。
- 综合顶层为 `static_level_top`。综合利用率报告显示 96 个 Slice LUT、20 个寄存器、0 个 BRAM、0 个 DSP、1 个 BUFG。结果文件位于 `vivado/andigan.runs/synth_1/`。
- 已在 WSL 中补齐 `gcc`、`libc6-dev` 和 `en_US.UTF-8` locale，并将 `/usr/bin/gcc` 配置为 Vivado 随附的 GCC 9.3.0。XSim 已完成展开和运行，输出 `PASS: one 800x525 frame wrap and active-video check`。

## 上板集成待办

当前工作区没有板卡 HDMI IP、Boolean 板 XDC 或可核对的 Pmod B 封装引脚表。因此 `static_level_top` 暂以像素时钟和 RGB/同步信号作为核心接口，尚未连接板载 100 MHz 时钟、CMT、HDMI 发射链路、复位、PS/2 或拨码开关。README 中要求的封装管脚不可凭猜测填写。

下一阶段应导入官方 HDMI/VGA-to-HDMI IP 与 Boolean 板约束，补充 CMT 时钟生成和顶层 pin mapping，再进行 HDMI 上板验证。之后按 README 继续添加 PS/2、双人运动碰撞、机关和游戏状态机。
