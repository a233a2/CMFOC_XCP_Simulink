# CMFOC3.1 · ABZ 有感 1.7

CH343 串口 6 Mbaud，26 路监控按 1 kHz 上传。保留一个 SLX。主频已调整为 192 MHz，使用本标签配套文件。[本版启动改动与测试](docs/START.md)。上一版已完成 1200 rpm、M2 1 A 与 2 A 短时对拖通信复测。[查看两版 ia 实测图、500 Hz 与 1000 Hz 对照及启动保护记录](docs/current/README.md)。

[本版下载](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.7) · [通信测试与限制](docs/LINK.md) · [部署教程](docs/DEPLOY.md)

## ABZ 有感 1.5 历史带载结果

ABZ 有感 1.5 仍使用同一份 SLX，新增 1200 rpm 分级制动试验和分层中文注释。2 A 档 ABZ 实测 1200.01 rpm，加载最低 1184.48 rpm，卸载最高 1214.59 rpm。 仅验证短时正向加载。

[历史版下载](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.5) · [1200 rpm 操作和实测](docs/FAST.md) · [配套部署教程](docs/DEPLOY.md)

![高速对拖](docs/fast.png)

## 有感 V1.4 基线说明与历史数据

**独立例程**　[M1 强拖启动与 SMO 无感控制](https://github.com/a233a2/CMFOC_XCP_Simulink/tree/examples/smo) · [SMO 1.1 下载](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_SMO_V1.1)。已实测 600 rpm、M2 短时 1 A 加载。两版模型与固件同名，请独立解压并配套使用。下文为有感主线。

面向 **CMFOC3.1 / GD32F527RM / Kinco 200 W** 的 MATLAB R2024b 工程。板上运行 Simulink 生成的双环 FOC，电脑通过串口 XCP 修改给定、采集波形。M1 控制转速，M2 可在单独定向后施加反向转矩。

**当前验证范围**　两台 Kinco 刚性联轴，M1 保持 600 rpm，M2 分两轮短时加载至 1 A。最高档制动 Iq 实测 0.999 A，末段转速 599.99 rpm，加载最低 579.05 rpm，卸载最高 622.10 rpm。需要双 ABZ、单独定向和同版固件。尚未验证持续带载和热平衡。

[部署教程](docs/DEPLOY.md) · [实测数据与局限](docs/BENCH.md) · [下载配套固件](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.4)

[300 → 450 → 300 rpm 在线调速实测](docs/BENCH.md) · [版本定位与改动](CHANGELOG.md)

![600 rpm 对拖，M2 分别加载 0.75 A 和 1 A](docs/power_1000mA.png)

## 只需打开一个模型

双击 [CM31_M1_XCP.slx](models/CM31_M1_XCP.slx)，在首页选择入口。打开时默认 External，Mode 和 Lease 均为 0。入口只负责切换和导航，点击后再运行。切换前请先停止并断开 XCP。

| 首页入口 | 操作 |
| --- | --- |
| Normal 离线仿真 | 进入「离线闭环」，点运行观察轴速、ia、Id/Iq。给定从 30 切到 60 rpm，2 s 加入 0.005 N·m 负载。右上角可切回外部模式 |
| External 外部模式 | 进入 1 kHz 监控面板，连接板卡后 500 Hz 上传。Mode=0 只采集，Mode=1 运行板载虚拟对象，Mode=2～5 为实机模式，均需脚本续期 |
| 打开双环 FOC | 进入「离线闭环 / 双环 FOC」，修改 Clarke、Park、速度 PI、dq 电流 PI、逆 Park 和 SVPWM |

[PreRUN.m](models/PreRUN.m) 逐行说明串口、电机和调节器参数，打开时自动加载。请保留 models 下配套的 M 文件。V1.4 从同一份双环子系统生成固件，不需要另存控制器 SLX。从以前版本升级需要同步烧录 V1.4 固件，换目录首次连接前按教程生成本机构建信息。

![FOC 控制器](docs/CM31_M1_FOC.png)

ADC 以 20 kHz 触发控制器，速度环每 20 步更新一次。电流和速度双环均由模型生成。板端 [axis.c](firmware/axis.c) 负责采样、编码器角度、定位、辨向、给定斜坡、联锁和虚拟对象，[main.c](firmware/main.c) 调度外部模式会话，[rtiostream_gd32.c](firmware/rtiostream_gd32.c) 承载串口 DMA 收发。构建时从 SLX 提取控制器到内存，分别生成两路 20 kHz 控制器和 1 kHz XCP 监控代码。M2 在内存副本中将速度 PI 换成直接 Iq 给定，最后链接进同一个固件。

![外部模式面板](docs/CM31_M1_XCP.png)

## 最快的离线检查

在 MATLAB 中切换到仓库根目录，执行以下命令。无需接板或烧录。

```matlab
addpath('models')
validate_normal
validate_normal(600)
open_system('CM31_M1_XCP')
cm31_mode('normal')
```

![离线仿真](docs/CM31_M1_Normal.png)

## 版本与依赖

请使用同一版本的 SLX、ELF 和 HEX。固件构建使用本机已安装的 MathWorks 生成器和 XCP 源文件，仓库不包含 MATLAB 安装文件、生成的 C 缓存、编译器或调试器软件。GD32 外设库、CMSIS 等第三方组件保留上游文件头和 [许可文件](firmware/Licenses)。部署前请阅读 [硬件及版本要求](docs/DEPLOY.md)。
