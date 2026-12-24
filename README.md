# CMFOC 3.1 Hardware Support Package · 2.0.0

**hardware/v2 开发分支 · 2.1.0-dev.8.1**　[AS5600 闭环、连续运行与状态面板](docs/DRIVE25.md) · [双路编码器诊断与 PI 调参](docs/DUAL21.md) · [信号记录](docs/WATCH.md)。当前仅离线验证。下面的正式版下载仍为 2.0.0。

**统一双电机控制框架**　M1 速度与电流双环，M2 制动电流环。切换 DengFOC、Kinco 或自定义参数只需编辑同目录 PreRUN.m。Windows MATLAB R2024b。

[下载完整安装包](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/download/CMFOC_Hardware_V2.0.0/CMFOC_Hardware_2.0.0.zip) · [部署与二次开发](docs/DEPLOY.md) · [验证范围](docs/VERIFY.md)

**2.0.0 完整包中的固件为禁止驱动诊断版。** 仅用于 LED、采集与虚拟实验。Kinco 例程的工具条「构建固件」和「构建并下载」会生成可驱动版，不能用于维持诊断限制。两版的 XCP 校验字相同，不能仅凭连接成功判断板上版本。

## 首选入口 · DualFOC

Windows x64 本地完整包已内置 [Arm GCC](docs/ARM.md) 和 [GD32 版 OpenOCD](docs/OPENOCD.md)。完整解压后保留 tools/openocd，PreRUN.m 中 OpenOcdRoot 留空即可。GitHub 源码归档及 2.0.0 旧包未内置。

准备 Simulink、MATLAB Coder、Simulink Coder、Embedded Coder。解压完整包，在 MATLAB 进入包根目录，运行一次下面的安装命令。离线无需板卡。其他依赖见[原生模式](docs/NATIVE.md)。

```matlab
CMFOC_Install('COM10','dual')
open_system(fullfile(pwd,'Examples','DualFOC','DualFOC.slx'))
```

之后只需 [DualFOC.slx](Examples/DualFOC/DualFOC.slx) 和 [PreRUN.m](Examples/DualFOC/PreRUN.m)。打开 M1 滑块，选择 Normal 运行，点击模型中部「转速对比」查看仿真数据检查器中的中文曲线。M2 默认关闭。新实验请选「新建双电机 FOC」。[开关、模型与参数图解](docs/DUAL.md)

![DualFOC](docs/DualPanel.png)

原生 Monitor & Tune 默认在板上运行虚拟双机，关闭桥臂。实板已验证 62,066 帧连续采集、在线调速和重连。所有模型共用 CMFOC31 板卡名，切换两代模型前请先关闭上一代模型。

[Kinco ABZ 对拖台短测](docs/KINCO.md) 使用同一个 SLX 提取 M1 速度环和两路电流环。专用脚本控制定位和分级试转。实测 300 rpm 下分别施加 0.1 和 0.2 A 制动电流。预编译附件只适用于旧 ABZ / SMO。

![Kinco 双机实测](docs/Kinco20.png)

## 使用原生 Monitor & Tune

打开独立 SLX，配置同目录 PreRUN.m。保存修改，直接进入 **Apps → Run on Custom Hardware → Monitor & Tune**。模型默认打开为 Normal，点击原生按钮后才构建固件。dev.8.1 完整包自动注册 CMFOC Arm GCC。离线回归已运行到下载确认并取消。实际下载、串口连接、在线调参待实机验证。[原生模式操作与限制](docs/NATIVE.md)

## 历史例程与基础诊断

以下流程保留旧工程兼容性。Beta 12 的 [DengM1](docs/DENG.md) 和早期 [MotorLab](docs/TUNING.md) 用于复现实验。新控制算法从 DualFOC 开始。

选择 **CMFOC 3.1 → 空白诊断工程**，在单独目录指定模型名，即可生成 SLX 与 PreRUN.m。默认 Normal 仿真，双击 Fast 修改算法。支持单轴 10 / 20 kHz ADC 中断、1 kHz 面板、独立 ARM 构建和在线参数接口。[完整步骤与调参说明](docs/PROJECT.md)

**独立工程默认构建禁止驱动版**，使用各自的 ELF 与 HEX。发布附件中的预编译固件只对应 ABZ / SMO 两个 Kinco 模型。2.0.0 只适配独立工程模板，任意空白 SLX 和 Kinco 共用固件仍不能使用此原生入口。

![独立项目](docs/Project.png)

## 板级驱动库

在 CMFOC 3.1 → 硬件库中查找 Board ADC、Board ABZ、Board PWM、Board LED、Board AS5600。双击打开中文配置界面。Normal 使用仿真端口，生成代码通过 cm31_io.h 和 cm31_as5600.h 调用底层驱动。两套例程共用 20 kHz 读写入口，LED2 由外部模式模型直接控制。详见[驱动接口与限制](docs/DRIVERS.md)。

**AS5600 离线体验**　打开任一旧 Kinco 例程，在 Normal 模式下将顶层左下角 AS Port 设为 1。运行后在 SDI 查看 AS_FRAME，默认仿真输入对应 90°。本版提供独立监视，尚未用于 FOC 闭环。升级请成套替换模型、库和固件，Beta 5 固件不能直接连接新版模型。

## 1　完整安装旧 Kinco 例程

准备 MATLAB R2024b、Simulink、MATLAB Coder、Simulink Coder、Embedded Coder。验证环境为 Update 6。无需安装 C2000 支持包。解压到可写的短路径，在 MATLAB 中进入含 CMFOC_Install.m 的目录。首次使用建议新开 MATLAB 会话。

```matlab
cd('D:\CM31')
CMFOC_Install('COM10')
```

填 CH343 对应端口。也可不接板直接运行 `CMFOC_Install`，默认 COM10。出现 `INSTALL PASS` 后两套例程已配置。安装器不打开串口、烧录或使能电机。移动目录或更换电脑后重新安装。GitHub 的 Source code.zip 不含预编译附件，源码用户先运行 PowerShell 7 的 `./fetch.ps1`。

## 2　旧 Kinco 例程操作

| 例程 | 参数脚本 | 模型 |
|---|---|---|
| 有感 | [ABZ / PreRUN.m](Examples/ABZ/PreRUN.m) | [ABZ / CM31_M1_XCP.slx](Examples/ABZ/CM31_M1_XCP.slx) |
| 无感 | [SMO / PreRUN.m](Examples/SMO/PreRUN.m) | [SMO / CM31_M1_XCP.slx](Examples/SMO/CM31_M1_XCP.slx) |

1. 安装一次后进入所选例程目录。编辑同目录 PreRUN.m，按需要将 `cfg.Port = CMFOC_Port();` 改为 `cfg.Port = 'COM7';`。保留原行则跟随安装时设置的默认端口。
2. 保存并运行脚本，工作区会出现 cfg 和 FOC。也可直接打开 SLX，模型自动读取本目录配置。脚本不会使能电机。
3. 选择「离线仿真」后点击运行。切到「外部模式」前先按部署说明核对固件。点击工具条 PreRUN 打开的始终是当前模型的参数文件。
4. 改串口后在停止、断开状态重新运行脚本或重开模型。修改速度 Kp、Ki 后可停机应用，或在 Mode 1 虚拟运行时保持算法不变并点击「应用参数」。修改其他控制参数需重新构建和烧录。

以下限制仅适用于两套 Kinco 例程。保留完整支持包的相对目录结构。辅助脚本、缓存及日志集中在 support/ABZ 和 support/SMO。请勿把两个文件单独复制到其他目录。Simulink 可能自动生成临时恢复文件。

## Simulink 工具条

安装后打开任一例程，在 Simulink 顶部选择 **CMFOC 3.1**。新会话打开本包模型时自动注册，也可以在根目录执行 `CMFOC_Toolstrip`。采用 [Simulink 自定义工具条机制](https://www.mathworks.com/help/simulink/ug/create-custom-simulink-toolstrip-tabs.html)，不需要修改 MATLAB 安装目录。

| 分组 | 操作 |
|---|---|
| 例程 | 选择有感 ABZ 或无感 SMO。切换前停止并断开，保留自己的算法改动。 |
| 开发 | 打开硬件库、编辑 PreRUN、切换离线仿真和外部模式。切换模式不会自动运行。 |
| 目标板 | 文件检查只核对本机文件。构建固件会生成双算法程序。构建并下载会在写入前显示 HEX 摘要并要求确认。 |

只运行预编译例程时无需点击构建。修改算法后保存、停机并断开，选择构建固件。首次使用选择包含 bin 的 Arm GCC 根目录。下载还需要 OpenOCD。详情见[部署流程](docs/DEPLOY.md)。

## 开发者命令

以后只需将 MATLAB 当前目录切换到支持包根目录。下列命令按需单独执行。

| 目标 | MATLAB 命令 |
|---|---|
| 离线有感仿真 | `CMFOC_Open('ABZ','normal')` |
| 离线 I-f 强拖与 SMO 仿真 | `CMFOC_Open('SMO','normal')` |
| 打开有感外部模式 | `CMFOC_Open('ABZ')` |
| 打开无感外部模式 | `CMFOC_Open('SMO')` |
| 单独查看控制算法 | `CMFOC_Open('SMO','foc')` |
| 只改共享端口 | 先关闭模型，运行 `CMFOC_Port('COM7')`，再打开 |
| 检查两套本机文件 | `CMFOC_Status` |

也可直接双击 Examples/ABZ 或 Examples/SMO 下的 CM31_M1_XCP.slx。模型同名，不能同时打开。切换前停止、断开并保存编辑。不要对整个仓库执行 genpath。

![外部模式界面](docs/CM31_M1_XCP.png)

## 3　连接真实主板

首次部署请核对板上程序与本版 HEX。**ABZ 和 SMO 共用同一组 HEX / ELF**，日常切换只需停车、断开、关闭原模型，再打开另一套。不要保存临时的外部模式命令值，保存 SLX 会改变文件摘要。

1. 按[部署步骤](docs/DEPLOY.md)校验并烧录一次。请使用本版配套 HEX 和 ELF。
2. 两轴停稳、确保能独立断电，关闭模型，运行 `CMFOC_Verify` 验证两套例程的静止采集和虚拟电机。此命令需要实板，仅请求 Mode 0 和 1。
3. 手动操作时打开外部模式，保持 Mode、Lease、Load A 为零，连接并运行，点击模型左下方的「应用 PreRUN 速度 PI」。查看右下角「算法与增益」，确认 1 为 ABZ 或 2 为 SMO，并核对 Kp、Ki。每次重新连接都要应用。查看回读不会启动实机。
4. 修改速度环 Kp、Ki 后，停机再应用即可。电机常数、限幅、其他 PI 和算法改动需重新生成并烧录。SMO 仍依赖 ABZ 执行保护与 M2 加载。

## 4　Simulink 二次开发

- 点击模型下方「打开 CMFOC 3.1 信号库」，或执行 `open_system('CMFOC31_lib')`。项目根目录在路径上时，刷新 Library Browser 后查找 CMFOC 3.1。库注册使用 [MathWorks 的 slblocks 机制](https://www.mathworks.com/help/simulink/ug/adding-libraries-to-the-library-browser.html)。
- 在开发副本使用 12 个原生 Selector 块，从 29 路 single 输入帧选取信号。只想换曲线时优先在 SDI 中勾选已有信号，取消勾选即可隐藏。关闭图窗不会减少串口帧宽。过多同步绘图会拖慢界面。
- 在两个模型中保持相同的外部模式面板结构。修改离线闭环中的算法后，保存关闭模型，在 MATLAB 执行 `CMFOC_Build('D:\tools\gcc_arm')`。执行结束不会烧录。任一模型 XCP 结构不兼容时构建会终止。
- 适用范围为本项目两套例程。新增的快环接口依赖 CMFOC 调度器和约定端口。任意空白 SLX 还不能直接部署。详见[测试边界](docs/VERIFY.md)。

![CMFOC 3.1 信号与快环接口库](docs/Library.png)

上半部 12 个蓝色块解析 1 kHz 遥测，下半部 5 个块面向 20 kHz 控制器。两套例程的双环 FOC 均直接引用 Fast inputs 和 PWM ABC。详见[接口定义](docs/DEPLOY.md)。

本包为学术环境生成的预发布实验版本。生成代码带 Academic License 使用范围提示，商业用途需另行确认授权。docs/v1 及 docs/current 是历史资料。
