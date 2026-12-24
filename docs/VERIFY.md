# 2.0.0 · 验证记录

## 2.0.0 · CMFOC31 / R2024b

- 同一板卡名按模型切换通信配置。旧 ABZ 禁驱镜像重连 4,140 帧。旧工程和新模板避免同时打开。
- DualFOC 原生 Monitor & Tune 禁驱实板下载，6 Mbaud、1 kHz。连续 62,066 帧，最大间隔 1 ms，快环峰值 11.62 µs，零超期。重开模型连接后 3,010 帧零给定。十项具名参数回读成功。
- [Kinco ABZ 专用台架](KINCO.md) 使用同一模型抽取两套控制器。24 V / 5 A，M1 两次 30 rpm 短测末 400 ms 均值 30.45、29.84 rpm。M2 定向 1,670 计数。240 → 300 → 240 rpm，0.1 / 0.2 A 制动，末 400 ms 分别为 299.99 / 300.00 rpm。对拖记录 12,278 帧，最大间隔 1 ms，故障 0，快环峰值 8.25 µs。
- 真实电机仅短测。连续采集用板上虚拟对象。实机试验采用独立构建、下载和 External Mode 脚本。发布前对台架参数标识和验收脚本做了加固，重新构建并对比两轴生成的 C，去掉注释和空白后与试转版本相同。加固后未重复转动。未验证通用电机实机运行、长期带载或高于 300 rpm 的新版驱动。

## Beta 14 · DualFOC 数据检查器

MATLAB R2024b，Normal 检查器中验证 11 条命名标量、四套选图与 300 rpm 速度反馈。模拟 BOARD_FRAME 验证 12 列映射。无实机测试。

## Beta 13 · 统一双机框架

R2024b 的 tests/dual_foc_smoke 覆盖六组电机、联轴及开关组合与运行中加载、关断。DengFOC 和 Kinco 联轴工况均在 300 rpm 跟踪 −0.05 A。重开两个滑块绑定正确。Normal 3.25 s → 外部 inf → Normal 3.25 s。独立板卡 CMFOC31，旧 ABZ / SMO / ABZ 切换与轻量安装通过。DualFOC 独立与联轴配置均使用无效串口、模拟下载对话框完成 ARM 构建，在 OpenOCD 之前取消。此时 startApplication 失败符合预期。未下载、未进行实机实验。

## Beta 12 · M1 单路 AS5600

R2024b 的 DengM1 已通过 Normal 负载仿真、保护单测、原生 ARM 构建及本地匹配检查。ELF 存在三项 J5 接口、RAM 占空比和六个可调 PI 符号。未下载、未测本版传感器时序、未驱动。复现见 [DengM1](DENG.md)。预编译共享诊断附件与 Beta 11 相同。

## Beta 11 · 禁止驱动诊断实测

- CMFOC3.1，两个独立电机，I²C AS5600。使用预编译 ABZ 面板、CH343 和 6 Mbaud。Mode、Lease、Load A 保持 0。SWD 核对两路主输出关闭。无试转。
- 一套编码器在 J5、J6 分别返回状态 32。另一套在两个端口均返回 64，交换后异常随外部组件移动。交换后的采集共 10,884 帧，最大帧间隔 1 ms，母线中位值 23.84 V。先前一段因 SDI 存储不足有 2.614 s 缺口，不计入连续性验证。
- 主机 SimulationStatus 为 external，实际目标 ExtModeTargetSimStatus 为 running。修正状态判断后在采集模式回读算法 1、速度 Kp 0.014、Ki 0.36。此测试不包含电机带转或独立项目 Monitor & Tune 的实板下载。

## Beta 10 从 Normal 直接启动

- MotorLab 副本从 Normal 触发原生回调，无需手动准备。连续两次都到达下载确认，取消后返回 Normal。第二次复用已校验的准备产物。
- tests/direct_native_smoke.m 从空目录创建基础模型并重开，验证直接运行 Normal 不产生固件，保存新串口后触发原生回调，两次取消及复用后再次运行 Normal。
- 测试使用不可用的串口编号与自动取消的对话框。R2024b 的临时模式属性和测试回调有版本依赖。未验证其他 MATLAB 版本或手动点击 GUI，未验证实际下载、复位、串口握手与带电操作。

## Beta 9 原生 Monitor & Tune

R2024b，独立 MotorLab 工程副本，使用不存在的 COM999999、空下载工具和自动取消的确认框。通过实际 DefaultHardwareBoardHandler.extModeOneclick 回调进入 GNU Arm 构建、TargetFrameworkLauncher、CMFOC_ExecutionTool.loadApplication 和 startApplication。回调进入确认框后按计划取消，未调用 OpenOCD。此项使用 R2024b 内部回调做测试，正式运行使用 MATLAB 硬件选项卡。

- MotorLab 的禁止驱动版占用 Flash 35,428 B、RAM 33,016 B。回到 Normal 后重新仿真为 60.0000 rpm。
- 统一等待主机启动的编译宏，固定启动汇编的中间文件名，避免再次链接时出现不同的 ELF 文件。保留对生成目录和工程目录的 ELF 一致性检查。
- tests/native_project_smoke.m 从空目录新建基础模板并调用工具条命令。tests/oneclick_smoke.m 仅允许 COM999999 的测试副本。
- 没有验证实际烧录、复位、串口握手、在线调参或桥臂。没有在 GUI 内手动逐项点击。

## Beta 8 独立工程验证

- R2024b 在独立目录打开 MotorLab，Normal 仿真两次终值均在 60 ± 0.1 rpm 内。速度 Kp 从 0.014 改到 0.008，瞬态最大差 18.039 rpm。改名、改界限、越界均拦截。
- MotorLab 生成代码链接 ARM，Flash 36,028 B，RAM 33,024 B。MEX 运行生成的控制器和虚拟对象，覆盖参数表不匹配、破损帧、越界、整组生效与复位。[测试波形](TUNING.md)
- native_smoke 只检查目标描述对象和文件预检。未打开 COM、未下载、未测真实 XCP 或 ISR 时间。以下旧版记录保留用于追溯。

## 共用固件基线

Windows，MATLAB R2024b，Arm GCC 15.2.1。Kinco 双例程共用一份固件，独立项目各自生成固件。

| 测试 | 结果 |
|---|---|
| ABZ Normal | AS_FRAME 3001 个样本均为 [1024 90 1 32] |
| SMO Normal | AS_FRAME 3001 个样本均为 [1024 90 1 32] |
| 两套 ERT 顶层原生 XCP 校验字 | 2072650300 / 3803129144 / 3567212324 / 1546831472 |
| ARM 链接 Flash / RAM | 诊断版 48,832 / 36,208 字节 |
| C 调度器虚拟对象 ABZ → SMO → ABZ | 30.000 / 300.003 / 30.000 rpm，三段故障均为 0 |
| 保护测试 | 空配置启动、非法增益、运行中切换均被拒绝，断开清零 |
| 信号库 | 12 个遥测块接入独立模型，经 1 至 29 测试向量验证 |

Beta 3 的 5 个快环块用独立向量逐路校验，17 个输出组全部通过。Beta 3 工具条验证使用 R2024b 注册、执行 JSON 中的例程切换和模式命令、拦截未保存改动。以模拟对话框和无效 OpenOCD 占位文件执行构建并取消下载，未调用调试器。未逐个手工点击 GUI 按钮。

## Beta 7 独立工程

在 R2024b 中执行 `addpath('tests'); project_smoke('D:/tools/gcc_arm')`，替换工具链路径。两个不同名字的新模型均通过创建、保存重开、Normal、生成代码、ARM 编译、切换 External（未连接）、模型改动拦截。使用生成的 CM31_Task、真实调度源文件和模拟 ADC 输入，M1 20 kHz 分频至 10 kHz，M2 为 20 kHz。两组测试增益 3 改 4 时结果 7 变 9，非法值被拒绝。支持包目录外的 ScopeLab 通过移除会话路径后的重开、仿真、文件核对和模式切换。

Kinco 固件 MEX 回归在 ABZ / SMO / ABZ 虚拟运行中分别更新速度 PI 并检查回读及生成变量，切换算法仍被拦截。未实测串口参数写入、中断频率、下载、功率级或真实电机。模型校验字与 Beta 6 相同，升级固件需以文件摘要为准。

## Beta 6 参数与角度采集（历史记录）

- 五个板级块的 Normal 测试通过。AS5600 覆盖关闭、零位、反向、回绕、非法计数、磁场异常和越界零位。ABZ 与 SMO 生成相同结构校验字。共享采样与写入的生成代码已检查通道输入。
- dual_smoke 通过 MEX 及模拟寄存器运行实际 AS5600 驱动，检查地址、寄存器、数据拼接、M1/M2 缓存隔离、关闭窗口、异常应答、超时与中断拒绝。该测试不覆盖实际总线时序。
- 未连接或烧录硬件。Beta 6 需要后续实测 I²C 波形、磁场状态、角度、XCP 上传和桥臂位图。工具条、双例程切换与参数隔离离线回归通过。

## 复现

1. 在新目录解压完整包，进入根目录。MATLAB 执行 `CMFOC_Install('COM17')`，此处 COM17 仅为离线替代值。
2. 执行 `addpath('tests'); pair_smoke; host_smoke; library_smoke; fast_smoke; io_smoke; as5600_smoke; panel_smoke; tab_smoke`。检查两套模型来回切换、共享 ELF 路径、未保存编辑拦截和库块输出。
3. 维护者在独立副本用 `CMFOC_Build` 指定 Arm GCC 根目录，然后执行 `dual_smoke`。后者用 MSVC 2017 MEX 编译实际 axis.c 和四份生成控制器，以模拟寄存器和 ADC 替换硬件。任何桥臂使能调用都会使测试失败。
4. 在 PowerShell 7 中运行 `./tests/package_check.ps1 -Archive <完整包路径>`。仅损坏解压副本的 ELF，验证下载前拦截。

历史记录中 Beta 5 只烧录了禁止驱动诊断版，OpenOCD 校验成功。首次联机脚本在连接前遇到工具条重复注册，停止实机验证。以上虚拟对象结果不包含串口传输、实际中断时序、实测速度或电机负载。后续必须先在实板验证 CMFOC_Verify，核对算法回读、丢帧、异常断开和桥臂状态。旧版本实测数据不作为本版本试验结果。

## Beta 4 参数隔离（历史记录）

在独立测试副本中按 SMO、ABZ、SMO 顺序运行同名脚本并打开 SLX。SMO 读取 COM34 和 Kp 0.007，ABZ 读取 COM17 和 Kp 0.012，切回 SMO 后保持原值。串口仅用于核对 ExtModeMexArgs 字符串。默认参数生成的 HEX 与 Beta 3 完全一致，SHA-256 为 54d7ba9931f77043b8bcc5951902a01e12cacdfb2ea1f50232ccc153417aecbe。

## Beta 5 驱动回归

修复工具条重复注册后，在同一 R2024b 会话连续两次调用 CMFOC_Toolstrip 均成功。io_smoke、dual_smoke、tab_smoke 和 pair_smoke 通过。覆盖四个驱动块 Normal 输出、MEX 模拟外设、整数计数、越界与非法 PWM 写入拒绝，以及 ABZ → SMO → ABZ 参数隔离。未再次连接实板，LED 回读、ADC 精度和 ABZ 实际计数仍待验证。

## 2.1.0-dev.6 · Windows R2024b 离线回归

- tests/openocd_root_smoke.m 验证绝对路径、带空格的相对路径、缺失脚本、显式错误路径、留空及旧工程。两套 Kinco 测试目录均自动解析到本机 OpenOCD，未调用调试器。
- tests/direct_native_smoke.m 使用无效 COM 和模拟工具目录。原生入口两次请求 generated/DirectLab.exe 占位名，实际生成 DirectLab.elf。执行服务仅在 Windows、指定 ARM 工具链、同目录同名且占位文件不存在时映射，继续校验两份 ELF 及工程摘要。两次进入确认均模拟取消，第二次复用构建并恢复 Normal。取消产生的 startApplication 提示符合预期。未验证实际烧录、串口连接和电机运行。

## 2.1.0-dev.8 · 内置 ARM 工具链离线验证

R2024b 测试会话移除 SupportPackages 搜索路径，断言原有 GNU Tools for ARM Embedded Processors 不可见。基础模型两次原生回调自动取消并复用。Kinco ABZRead 双轴禁驱模型和独立解压后的 Virtual DualFOC 使用 CMFOC Arm GCC 15.2.1 生成 ELF、HEX，执行服务校验后模拟取消并恢复 Normal。Windows PowerShell 5.1 以 -File 校验两套旧例程。测试机已有其他工具条注册，可能报告重名警告。未验证全新电脑、驱动安装、实机下载或控制性能。
