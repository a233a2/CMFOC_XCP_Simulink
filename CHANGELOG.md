# 版本定位

## Hardware 2.0.0-beta.14 · 2026-12-19

- DualFOC 在 Normal 记录 11 路具名标量，替代 logsout 中的 SIM_FRAME。模型顶层提供转速、电流、加载、相电流与自由选图入口。
- 外部模式保留 BOARD_FRAME 与 PARAM_FRAME。支持停止后在主机拆分命名，未做实机通信测试。

## Hardware 2.0.0-beta.13 · 2026-12-18

- DualFOC 统一两路 FOC。顶层双开关和可点击的算法入口，M1 速度与电流双环，M2 单独制动电流环。两台 PMSM 可联轴，PreRUN 选择机型，开关默认关闭。
- 合并板卡为 CMFOC31，切换模式保留用户仿真时长。轻量安装 CMFOC_Install('COM10','dual')。保留历史例程，新增工程统一使用双机模板。
- 仅做离线验证，独立目标仍运行虚拟电机。另附共享诊断镜像仅供旧 Kinco 面板。

## Hardware 2.0.0-beta.12 · 2026-12-18

- 新建 M1 单轴模板及 DengM1 独立例程，支持单转子 PMSM、AS5600 量化测速、可调负载和图形化双环。
- PreRUN 集中设置电流、持续过载、堵转、母线、转速与编码器保护。保护值停机修改，六项 PI 保留现有调参接口。
- M1 专用禁止驱动构建在前台采样 J5，ADC 中断仅读取快照并计算。未上板验证。原 ABZ、SMO 预编译诊断镜像不变。

## Hardware 2.0.0-beta.11 · 2026-12-18

修复 R2024b 外部模式下主机状态导致在线调参被拦截的问题。新增 [AS5600 静止采集与分段分析](docs/DRIVERS.md)。沿用禁止驱动固件，已实测参数回读和两路接口。

## Hardware 2.0.0-beta.10 · 2026-12-18

独立工程保持 Normal 打开。点击原生 Monitor & Tune 时自动准备，保存 PreRUN 后刷新串口，支持同会话校验复用和取消下载后恢复 Normal。仅验证到自动取消确认，未上板。预编译附件仍为 Kinco 禁止驱动诊断版。[操作说明](docs/NATIVE.md)

## Hardware 2.0.0-beta.9 · 2026-12-18

独立模型接入 R2024b Run on Custom Hardware。新增会话板卡注册、GNU Arm 原生构建及部署前一致性校验。Monitor & Tune 原生回调已离线测试到下载确认并取消。禁止驱动，未上板。Kinco 双例程沿用 Beta 8 诊断镜像。详见[原生模式](docs/NATIVE.md)。

## Hardware 2.0.0-beta.8 · 2026-12-18

新增独立虚拟 FOC、最多 24 个具名快环参数、成组校验和回读、独立连接入口及原生接口离线预检。保留 Beta 7 工程入口。只验证仿真和代码，未上板。详见[操作步骤](docs/TUNING.md)。

## Hardware 2.0.0-beta.7 · 2026-12-17

合并独立建模和 ADC 快环调度。新建工程可在支持包外工作，具备单轴 10/20 kHz、独立构建和禁止驱动的下载入口。应用参数按钮读取本项目的四个指令量或 Kinco 速度 PI。Kinco 虚拟运行允许同算法更新 PI，不允许实机带转热改。仅离线验证。

## Hardware 2.0.0-beta.6 · 2026-12-17

新增五个板级块的中文参数界面，ABZ 和 SMO 面板共用只读 AS5600 监视通道。支持 M1/M2 选择、单圈机械零位、方向和磁场有效性。默认关闭，不参与电机闭环。新增共享快环通道构建检查。诊断版只完成离线验证，附带的 HEX 和 ELF 不能驱动桥臂。升级需同时更新模型、库和固件。

## Hardware 2.0.0-beta.5 · 2026-12-17

新增四个板级驱动块，ERT 生成 ADC、ABZ、PWM、LED 调用。保留 Beta 4 两文件布局。预编译附件为禁止驱动诊断版，增加驱动模拟、正常仿真与下载前检查。已烧录并校验诊断版，外部模式实机测试待补。

## Hardware 2.0.0-beta.4 · 2026-12-17

每个例程只发布一份 PreRUN.m 和一份 SLX，参数脚本与模型同目录。辅助脚本及构建产物移到 support。工具条根据当前 SLX 定位参数，双算法构建按例程解析电机参数并拦截共用硬件配置冲突。请解压到新目录，保留旧版配置供手动比对。

## Hardware 2.0.0-beta.3 · 2026-12-17

原生 Simulink 自定义工具条，支持模型选择、模式切换、开发和构建下载入口。硬件库新增 5 个 20 kHz 控制接口，两个 SLX 链接同一库。构建及下载时核对库文件。保持 Beta 2 统一 XCP 帧和一份 HEX，升级请更换整包。离线验证通过，实机下载、通信和电机测试待进行。

## Hardware 2.0.0-beta.2 · 2026-12-17

ABZ 与 SMO 统一固件，首次升级需烧录一次。保留两份可编辑 SLX 与原生 XCP 校验。新增停机选择算法、速度增益应用、29 路遥测、12 个 Simulink 库块、MATLAB 构建入口和静止通信验证脚本。已验证软件与交叉编译，实机待测。回退请使用 Beta 1 整包及对应旧固件。

## Hardware 2.0.0-beta.1 · 2026-12-17

硬件支持包首个预发布版。统一 CMFOC_Install、PreRUN、模型选择、硬件注册、通信底层、构建和可选烧录。ABZ 1.7 与 SMO 1.3 保留各自的固件和结构校验。两套控制器从同一代码树构建，输出与各自原 HEX 一致。[测试边界](docs/VERIFY.md)。

下列条目为有感版历史记录，旧部署命令仅适用于对应标签。

## ABZ 有感 1.7 · 2026-12-16

[预定位与启动回归](docs/v1/START.md)。

## ABZ 有感 1.6 · 2026-12-16

CH343 串口 6 Mbaud，26 路监控按 1 kHz 上传。保留一个 SLX。主频已调整为 192 MHz，使用本标签配套文件。本版验证了无输出通信和板载虚拟电机，尚未复测实机带载。 [通信验证](docs/v1/LINK.md)。

## ABZ 有感 1.5 · 2026-12-16

ABZ 有感 1.5 仍使用同一份 SLX，新增 1200 rpm 分级制动试验和分层中文注释。2 A 档 ABZ 实测 1200.01 rpm，加载最低 1184.48 rpm，卸载最高 1214.59 rpm。 仅验证短时正向加载。 [实测与使用限制](docs/v1/FAST.md)。升级请同步更换 SLX、ELF、HEX。

| 版本 | 适用场景 | 固件关系 |
| --- | --- | --- |
| [V1.4](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.4) | 600 rpm 双机分级对拖，M2 短时制动 Iq 至 1 A | 同步更新 SLX、ELF、HEX 及脚本 |
| [V1.3](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.3) | M1 续期启停和双 ABZ 小电流主动对拖 | 必须更新 SLX、ELF 和 HEX |
| [V1.2.1](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.2.1) | 单次闭环在线升降速 | 沿用 V1.2 的 HEX、ELF 和 SLX |
| [V1.2](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.2) | 单 SLX，M1 编码器调速 30、300、600 rpm 限时实测 | 需要新版 HEX 和 ELF |
| [V1.1](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.1) | 单 SLX，验证 Normal 与 External 切换 | 与 V1.0 共用固件 |
| [V1.0](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.0) | 三模型，通信和首次 30 rpm 接管基线 | 速度波动较大 |

## V1.4 · 2026-12-16

- 7b3a6a8 新增 600 rpm 对拖和两级 power 脚本。M1 速度环输出上限调整至 1.75 A，正向积分上限 1.60 A。仅 600 rpm 对拖闭环提高相电流保护阈值，M2 制动斜率为 8 A/s。保留 300 rpm 小负载试验。
- plot_dyno 从加载、卸载斜坡起点统计波动。两轮短测通过，1 A 档末段实测 599.99 rpm。详见[曲线与测量窗口](docs/v1/BENCH.md)和[部署步骤](docs/v1/DEPLOY.md)。
- 仍使用单一 CM31_M1_XCP.slx。切换版本后重新生成本机构建信息，烧录同标签 HEX，配合相同版本 ELF。

## V1.3 · 2026-12-15

- bfadb55 引入双路交错 ADC 与 20 kHz 控制、M1 持续启停、M2 定向、26 通道和对拖状态机。启停通过，但首版 M2 Iq 给定断线，不能用于加载。
- 72f481a 修复 M2 生成代码并增加转矩给定检查。该提交的主机负载参数类型尚未修复。
- bf9b695 保持运行时参数类型，加入曲线分析与制动电流验收。正式使用 V1.3 标签下的配套文件。详见 [实测报告](docs/v1/BENCH.md)。

## V1.2.1 · 2026-12-15

主机测试提交 df9c242。新增 validate_link('tune') 在线调速与 check_speed_steps 离线分段验收。300 → 450 → 300 rpm 在同一闭环内通过，波形和验收窗口见 [测试报告](docs/v1/BENCH.md)。不改变板端上限或运行时长。

## V1.2 · 2026-12-15

1. 算法提交 66d3b0d。沿用 C2000 Kinco200W 的 3 极对、2500 线、Rs、Ld、Lq 和线间峰值 Ke。参考工程采用 800 Hz 电流带宽。CMFOC 按 600 Hz 初值，Kp = 2πfL，Ki = 2πfRs，分别在 d 和 q 轴使用实际电感。20 kHz 快环、1 kHz 速度环不变。速度 PI 改为 0.014 A/rpm、0.36 A/(rpm·s)，积分限幅 ±0.65 A，Iq 限幅 ±0.72 A，速度滤波新采样权重从 0.12 改为 0.30。
2. 600 rpm 下估算相反电势峰值为 11.9557 × 0.6 / √3 ≈ 4.14 V。每轴电压限幅从 2.8 调至 6.5 V，调制跨度上限 0.54，输出检查范围 22% 至 78%。闭环分段加速，转速保护跟随内部斜坡，取 110 rpm 与斜坡值加 75 rpm 中的较大值。最大行程 31 圈，Z 增量上限 32。保持 1 A 相电流保护、5.5 s 定时、心跳和 M2 禁驱。
3. 回归与发布记录见 [实测报告](docs/v1/BENCH.md)。尚未验证长时间运行、反转或 M2 主动加载。升级与回退均需同时切换源码、HEX 和 ELF，重新生成本机 XCP 信息。不要仅凭连接成功判断参数版本。

后续版本分别记录算法提交、验证条件、未通过项目、二进制校验和及 Git 标签。

## 2026-12-16 · 6 Mbaud 带载验证补记

沿用当前发布固件，补充 1200 rpm 实测、A 相波形和采样密度对照。[实验记录](docs/v1/current/README.md)。
