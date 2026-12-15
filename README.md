# CMFOC_XCP_Simulink_V1.0

面向 **CMFOC3.1 / GD32F527RM / Kinco 200 W** 的 MATLAB R2024b 工程。板上运行 Simulink 生成的双环 FOC，电脑通过串口 XCP 修改给定、采集波形。首版仅驱动 M1，M2 与 M1 刚性连接，随轴被动旋转。

**当前验证范围**　Normal 仿真、静止通信、板载虚拟电机和在线改参已通过。实机已进入速度闭环并转过约一圈，30 rpm 稳速验收尚未通过。真实输出限时 5.5 s，包含定位及辨向。本版用于调试，暂不支持持续带载或主动对拖。

[部署教程](docs/DEPLOY.md) · [实测数据与局限](docs/BENCH.md) · [下载配套固件](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.0)

## 从哪里开始

| 目的 | 打开文件 | 说明 |
| --- | --- | --- |
| 不接板，先看速度和相电流 | [CM31_M1_Normal.slx](models/CM31_M1_Normal.slx) | 引用同一份 FOC，30 → 60 rpm，2 s 加入 0.005 N·m 负载 |
| 修改算法 | [CM31_M1_FOC.slx](models/CM31_M1_FOC.slx) | 原生模块实现 Clarke、Park、速度 PI、dq 电流 PI、逆 Park、SVPWM |
| 连接板卡，在线改速 | [CM31_M1_XCP.slx](models/CM31_M1_XCP.slx) | 1 kHz 监控，500 Hz 上传，打开默认禁用驱动 |
| 改串口、电机参数、PI | [PreRUN.m](models/PreRUN.m) | 中文逐项说明，加载模型时自动调用，工作区结构体为 FOC |

![FOC 控制器](docs/CM31_M1_FOC.png)

ADC 以 20 kHz 触发控制器，速度环每 20 步更新一次。电流和速度双环均由模型生成。板端 [axis.c](firmware/axis.c) 负责采样、编码器角度、定位、辨向、给定斜坡、联锁和虚拟对象，[main.c](firmware/main.c) 调度外部模式会话，[rtiostream_gd32.c](firmware/rtiostream_gd32.c) 承载串口 DMA 收发。XCP 模型与控制算法分开编译，最后链接进同一个固件。

![外部模式面板](docs/CM31_M1_XCP.png)

## 最快的离线检查

在 MATLAB 中切换到仓库根目录，执行以下命令。无需接板或烧录。

```matlab
addpath('models')
validate_normal
open_system('CM31_M1_Normal')
```

![离线仿真](docs/CM31_M1_Normal.png)

## 版本与依赖

请使用同一版本的 SLX、ELF 和 HEX。固件构建使用本机已安装的 MathWorks 生成器和 XCP 源文件，仓库不包含 MATLAB 安装文件、生成的 C 缓存、编译器或调试器软件。GD32 外设库、CMSIS 等第三方组件保留上游文件头和 [许可文件](firmware/Licenses)。部署前请阅读 [硬件及版本要求](docs/DEPLOY.md)。
