# Simulink 原生 Monitor & Tune · R2024b

2.0.0 支持从独立工程进入 Simulink 的 Run on Custom Hardware 应用。只用于禁止驱动的诊断工程，虚拟电机不会驱动桥臂。此流程与 Kinco ABZ / SMO 共用固件分开。

## 环境

1. 在 Windows 上安装 MATLAB R2024b、Simulink、MATLAB Coder、Simulink Coder、Embedded Coder。按[支持包安装步骤](../README.md)配置 CMFOC，切换版本建议重启 MATLAB。
2. 在 MATLAB 命令窗口执行下式，应返回 1。如果缺少工具链，请通过附加功能管理器安装含 GNU Arm 编译器的 Embedded Coder Support Package for ARM Cortex-M Processors。仅安装独立 Arm GCC 不能保证在 MATLAB 注册工具链。
3. 只做仿真时使用 Normal。如需离线检查构建，可以点“准备原生模式”而不下载。实际下载还需要 OpenOCD、DAPLink 和项目对应的 CH343 串口。

```matlab
any(strcmp(coder.make.getToolchains,'GNU Tools for ARM Embedded Processors'))
```

## 从虚拟电机开始

1. 选择 **CMFOC 3.1 → 新建双电机 FOC**。也可以打开 Beta 8 的独立工程。保持 SLX 和 PreRUN.m 同目录，保存修改。DualFOC 先在 Normal 中打开 M1，运行后点击「转速对比」。
2. 按设备管理器设置 PreRUN.m 的 cfg.Port。波特率固定 6000000。保存脚本和模型。支持包在当前会话注册诊断板卡。打开模型和普通 Normal 仿真均不构建固件。
3. 打开 **Apps → Run on Custom Hardware**，在硬件选项卡检查目标为 **CMFOC31**。连接选择 **External Mode Connection**。串口及 ELF 路径来自当前工程，无需手填 MEX 参数。可以直接使用原生按钮，手动“准备原生模式”保留为排查入口。
4. **默认仅测试虚拟电机。** 确认设备停稳、输出关闭且可随时断电后，点击硬件选项卡内的 **Monitor & Tune（监控并调节）**。Simulink 会检查构建并调用执行服务。下载时自动读取同目录 PreRUN.m 的 OpenOcdRoot。确认弹窗将覆盖板上程序并复位。只做离线检查时选取消，诊断查看器可能报告 startApplication 失败，未修改且已停止的自动准备模型会回到 Normal。
5. 连接完成后再观察 BOARD_FRAME。按[双电机操作说明](DUAL.md)修改和核对 PARAM_FRAME。停止并断开后，选 **CMFOC 3.1 → Normal** 回到离线编辑状态。请在 Normal 下保存算法，避免把临时部署配置写进 SLX。

## 第二次实验

- 在同一已打开的工程中重复点击，准备阶段会核对 SLX、库、配置、参数表、具名参数值、ELF 与 HEX。匹配时复用上次构建，原生工具链仍会执行自己的检查。修改串口只需保存 PreRUN.m。改动算法请先回到 Normal 并保存。
- 调试驱动源码、改动包含文件、修改快环依赖的自定义工作区变量时，选择 **CMFOC 3.1 → 准备原生模式** 强制准备。缓存只追踪支持包约定的参数，不分析任意外部依赖。
- 如果打开模型后没有显示诊断板卡，请检查 MATLAB 版本和工具链。切换支持包目录后重启 MATLAB，并重新按安装步骤配置。旧工程已有的“连接并运行”仍可使用。

## 常见提示

- **无法判断应用程序是否正在运行**。未连接时执行服务无法读取真实板端状态，返回 Unknown。不能据此判断板上固件或桥臂状态。
- **文件不匹配**。重新打开原工程，保存修改，再执行“准备原生模式”。不要把发布附件中的 CM31_M1_XCP.hex 复制给独立工程。
- **只需要重连**。已经下载同一版本时可使用 CMFOC 工具条“连接并运行”，避免重复下载。它走原有连接流程。
- **编译时间较长**。准备阶段先生成 Fast，再由原生 GNU Arm 工具链编译 1 kHz 监控模型、快环、XCP 和板级驱动。Monitor & Tune 会自行检查是否需要重新构建。

[MathWorks 外部模式连接说明](https://www.mathworks.com/help/rtw/ug/set-up-connectivity-between-simulink-and-target-hardware.html)

## 下载工具路径

在 PreRUN.m 的 cfg.Port 下方设置一行。旧工程未写此行时也按自动查找处理。

~~~matlab
OpenOcdRoot = '';  % 自动查找。手动指定时改成 'D:\Tools\openocd' 或相对本文件的 'tools\openocd'
~~~

指定目录应同时含有 bin/openocd.exe 和 openocd/scripts/interface/cmsis-dap.cfg，工具需支持 gd32f527。填写错误时下载中止，请修正后保存。留空优先使用支持包的 tools/openocd。若内置目录不存在，再依次查找 CM31_OCD_ROOT 环境变量、MATLAB 的 CMFOC31/openocd 首选项、.tools/openocd 及源码工作区的 CMFOC3.1/CMFOC3_Progrem/.tools/openocd。仅使用可信工具。无需手选目录，仍需核对烧录确认框。内置目录损坏时请重新解压。离线仿真不需要安装 OpenOCD。
