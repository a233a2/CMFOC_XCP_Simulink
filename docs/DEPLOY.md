# 从下载到首次采集

请先阅读[新版通信配置与限制](LINK.md)。首次部署后在无驱动状态验证通信，旧版高速档结果仅供参考。

高速档请完成部署后按 [1200 rpm 独立实测步骤](FAST.md) 操作。下文的 600 rpm 及以下试验保留原有流程。

## 1. 确认硬件和工具

本工程针对 CMFOC3.1、GD32F527RM、8 MHz 晶振、192 MHz 内核。不要将 HEX 写入 3.0 板。3.1 的母线分压进入 PA4，M1 ABZ 使用 TIMER1，两台电机的抱闸与电机控制分开处理。

| 项目 | 本次验证配置 |
| --- | --- |
| 主机 | Windows，MATLAB R2024b Update 6，Simulink，Simulink Coder，Embedded Coder。离线对象含 MATLAB Function 块 |
| 实机 | 两台 Kinco SMC60S-0020-30ABK-3DSH-(5)，3 极对，2500 线，每圈 10000 计数，刚性联轴 |
| 串口 | CH343，COM10，6000000 baud，8N1。适配器 TX 接 PC11，RX 接 PC10，共地，3.3 V 逻辑 |
| M1 编码器 | 通过 ABZ 转接板接 J32，A 到 PA15，B 到 PB3，Z 到 PC9。编码器侧 5 V，MCU 侧 3.3 V |
| M2 | J33，PA0 / PA1 TIMER4，PC14 Z，TIMER7 互补输出，PA6 BKIN，PC2 / PC3 电流采样 |
| M1 功率级 | TIMER0，PC0 / PC1 采样，PB12 为 BKIN，PD2 为故障输入 |
| 调试器 | DAPLink / CMSIS-DAP，SWD，连接 NRST。实测 xPack OpenOCD 0.12.0+dev1.16.0-01850-geb6f2745b-dirty，需要内置 gd32f527 flash 驱动 |
| 源码编译 | Arm GNU Toolchain 15.2.Rel1，arm-none-eabi-gcc 15.2.1，PowerShell 7。使用预编译包可以跳过 GCC |

断电接线。先固定双机和联轴器，确认线缆及人员远离轴系，有独立断电手段。V1.4 的 600 rpm 对拖实测使用 24 V、台式电源限流 5 A，两台抱闸均已释放。V1.3 的 300 rpm 记录使用 24 V、限流 1 A。M2 在模式 4、5 可主动输出，在其他模式随轴被动旋转。烧录会覆盖现有应用，应在轴系停止、原程序禁用输出时进行。不要在转动时用 SWD 暂停 CPU。

## 2. 获取同版本的模型与固件

下载 [SMO 无感 1.2 Release](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_SMO_V1.2) 中的 Source code (zip)，解压到较短、可写的目录，例如 `D:\CM31`。也可在 PowerShell 中执行

```powershell
git clone --branch CMFOC_XCP_SMO_V1.2 https://github.com/a233a2/CMFOC_XCP_Simulink.git D:\CM31
Set-Location D:\CM31
```

以下两种方法任选一种。所有相对路径均从包含 build.ps1 的工程根目录算起。

### A. 使用预编译固件

从同一 Release 下载 `CM31_M1_XCP.elf`、`CM31_M1_XCP.hex`，放入 `models\build\firmware\`。例如，下载到默认 Downloads 目录后执行

```powershell
New-Item -ItemType Directory -Force models\build\firmware | Out-Null
Copy-Item "$HOME\Downloads\CM31_M1_XCP.elf","$HOME\Downloads\CM31_M1_XCP.hex" models\build\firmware
Get-FileHash models\build\firmware\CM31_M1_XCP.* | Format-List
```

与 Release 中的 SHA256SUMS.txt 对照。HEX 用于烧录，ELF 留在主机上解析符号。请保留完整 DWARF 数据。仅有 HEX 无法完成本工程的外部模式连接。

**首次部署必须在本机生成 Simulink 构建信息。** 将 MATLAB 当前目录切换到本工程根目录，关闭同名模型，执行

```matlab
addpath('models')
generate_code
```

这一步只在本机生成 ERT 代码和 buildInfo.mat，不调用 ARM GCC、不烧录。R2024b 在 XCP 初始化时会读取 models/build/generated/CM31_M1_XCP_ert_rtw/buildInfo.mat。工程换路径、换电脑或清理 build 后需重新执行。后续直接双击 SLX。

### B. 从源码生成

关闭同名模型，替换下面两个示例路径。脚本会分别生成 FOC 和 XCP 的 ERT 代码，读取本机 buildInfo.mat，再调用 GCC 链接。

```powershell
.\build.ps1 -Matlab 'D:\MATLAB\R2024b\bin\matlab.exe' -GccRoot 'D:\tools\gcc_arm'
```

GccRoot 下应有 bin\arm-none-eabi-gcc.exe。检查 models/build/firmware 中的 HEX、ELF、fw.map 和 generate.log。只有在修改纯 C 代码且三份生成物均有效时，才可用 `-ReuseCode` 跳过生成。无需执行 make_models，显式传入 true 会覆盖手工修改的 SLX。

## 3. 烧录

OpenOcdRoot 下应同时有 bin/openocd.exe 与 openocd/scripts。先探测，再烧录和校验。若板上已经运行同一 HEX，可以跳过此步。

```powershell
.\flash.ps1 -OpenOcdRoot 'D:\tools\openocd' -ProbeOnly
.\flash.ps1 -OpenOcdRoot 'D:\tools\openocd'
```

脚本核验 Flash 后复位并恢复运行。固件上电等待主机，M1 与 M2 默认关闭。若出现 unknown flash driver，需使用带 GD32F527 支持的 OpenOCD。仅替换 cfg 无法增加 flash 驱动。

## 4. 单文件切换

在 models 目录只需打开 CM31_M1_XCP.slx。保留同目录配套脚本。打开默认进入外部模式，模型不会自动连接或启动。SMO 版第 20 路改为 Smo_rpm。第 3 路保留正向 ABZ 实测速度，虚拟模式下为虚拟轴速。从旧版本升级必须同步替换 ELF 并烧录 HEX。即使 XCP 结构校验通过也不能证明 PI 参数相同。

- **离线**。点击橙色「Normal 离线仿真」，在离线闭环中点运行。默认 3 s，步长 50 μs。双击「给定 rpm」和「负载 Nm」修改阶跃。查看此页五个 Scope，首页的 XCP 监控在离线时没有板端数据。
- **外部**。仿真停止后点击「切至外部模式」，返回首页。监控步长 1 ms，离线闭环会置灰以排除仿真对象，板端仍使用由其中的 FOC 子系统生成的控制器。外部实验改首页 Speed rpm。切回离线前先停止并断开连接。
- **修改控制器**。首页绿色「打开双环 FOC」可直接进入唯一的控制算法。改动后保存整个 SLX，先在 Normal 下验证，再关闭模型，按第 2 节 B 重新生成固件。普通的模式切换不需要重编译。
- 推荐使用模型上的入口，同步切换页面、时间和步长。若使用命令行，打开模型后执行 `cm31_mode('normal')`、`cm31_mode('external')` 或 `cm31_mode('foc')`。

### External Mode 首次连接

1. 关闭占用串口的串口助手、其他 MATLAB 会话及上位机。在 [PreRUN.m](../models/PreRUN.m) 中填写实际的 `cfg.Port`。仅更改 COM 号时保存并重开模型即可，波特率要与板端一致。
2. MATLAB 当前目录切到本工程根目录。避免与旧工程的同名 PreRUN.m 共用搜索路径。可运行 `which PreRUN -all` 核对。不要把 build 缓存递归加入路径。
3. 双击 models/CM31_M1_XCP.slx。打开时自动调用 setup31，注册 CMFOC31、设置生成目录、加载 FOC 和配套 ELF，Mode、Lease 回到 0。此设置会更改本 MATLAB 会话的 Simulink 文件生成目录。
4. 使用外部模式的连接、运行或 Monitor & Tune。板端程序已预先烧好。本工程由 PowerShell 部署，无需在 Simulink 中再次部署。先检查 Mode=0、Pwm=0、Fault=0、母线约 24 V。
5. 保持 Lease=0，先把 Speed rpm 改到 300 再切到 Mode=1。稳速后改到 600。打开「SMO 与轴速」，实际 ABZ 不应变化。将 Mode 改回 0，再停止并断开。

也可以保存并关闭 XCP 模型，然后执行自动检查

```matlab
addpath('models')
validate_link('idle')       % 静止，验证 12 次回显及速度写入
validate_link('virtual')    % 板载虚拟电机，两路 PWM 关闭
```

当前目录下的 models/build 会保存 CSV 与协议日志，同名测试会覆盖原文件。SDI 需开启记录并保留足够空间。磁盘空间不足可先导出需要保留的记录，再在独立 MATLAB 会话内用 `Simulink.sdi.setStorageMode('memory')` 做短测，完成后恢复原设置。

## 5. 实机 SMO 正转短测

**每个实机调用均会使联轴器和两台电机转动。** 第 1 节的台架条件须持续满足，抱闸释放、联轴器有防护、人员远离、有人监护并能立即断电。先通过 idle、virtual。保持 MATLAB 在工程根目录，关闭模型，一次仅执行一个命令。停稳后检查记录和 PASS 再继续。禁止手动连续刷新 Lease。出现故障先断开驱动电源并查因。Mode=0 会清除故障，请查看 models/build 中完整 CSV。

1. 执行 `validate_link('trial',300)`，确认扫角、强拖和 SMO 接管。随后可单独执行 `validate_link('trial',600)`。两次均限制 5.5 s，M2 被动随轴。实机给定下限 250 rpm。Mode=2 和定位相电流保护 1 A。
2. 离线查看启动记录可用 `addpath('tools'); plot_startup('models/build/trial_600.csv','models/build/start.png')`。State=8 包含强拖及接管，不能仅用该状态判定已切换。
3. 执行 `validate_link('align')` 单独定向 M2。确认结果 PASS、M2Ready=1、两轴停稳后再进入对拖。校准记录在 RAM，复位或改变接线后失效。双编码器必须接入。

## 6. 600 rpm 分级对拖

先完成静止与虚拟测试、低速检查和上文的 M2 定向。下列两次调用分别启动实机，**请逐次执行**。保持现场监护。复位或重上电后需重新执行 `validate_link('align')`，确认 M2Ready 为 1。每次试验前均需停稳并关闭模型。

1. 执行 `validate_link('power',0.5)`。M1 给定 600 rpm，M2 依次加载 0.20、0.50 A，中间卸到零。检查 PASS、轴系停稳、无故障，核对 models/build/power_500mA.csv。
2. 前一轮正常且台架条件未变时，执行 `validate_link('power',1)`。本次两档为 0.75、1.00 A。核对 models/build/power_1000mA.csv。相同档次重测会覆盖同名文件。
3. 停机后可离线绘图。以下命令只读采样记录，图形写入指定文件。

```matlab
addpath('tools')
plot_dyno('models/build/power_500mA.csv','models/build/power_500mA.png')
plot_dyno('models/build/power_1000mA.csv','models/build/power_1000mA.png')
```

Mode=5 支持 250～300 rpm 小负载档和固定 600 rpm 档。600 rpm 档通过 Load A 给定 M2 制动 Iq，最大 1 A，升降斜率 8 A/s。每个指令脉冲约 1 s，包含斜坡。脚本约 9.35 s 后撤销模式，固件上限 10 s，心跳超时 400 ms。加载期间保持速度给定不变。600 rpm 档请求正负载时，内部参考需达到 599 rpm，速度偏差不超过 50 rpm，SMO 与实测差值不超过 35 rpm，母线不超过 25 V，否则触发故障 10。

V1.4 的 M1 速度 PI 输出限幅为 ±1.75 A，积分范围 −0.65～1.60 A。600 rpm 对拖闭环采用 M1 2.05 A、M2 1.35 A 软件相电流保护，定向、单机和低速档仍为 1 A。参数见 [PreRUN.m](../models/PreRUN.m)。5 A 是台式电源设置，制动 Iq、相电流和电源输入电流应分开看待。

## 7. 二次开发与排错

- Speed rpm、Mode、Test word 是在线命令。电机参数、控制增益、限幅和波特率编译进固件。修改这类参数或 SLX 结构后，重新生成、编译并配套烧录。仅修改离线对象无需烧录。Normal 内的 bench_plant.m 已嵌入 MATLAB Function，直接修改脚本文件不会同步改动现存 SLX。
- 若 Init 提示 Incorrect arguments supplied to loadBuildInfo，先关闭模型，按第 2 节在本机执行 generate_code。不要复制其他电脑的 build 缓存。
- 如果提示 OPEN_PROTOCOL 校验和不匹配，核对版本、ELF 路径、板上 HEX 及是否有其他工程的模型同名。若 DWARF Parser 报错，检查是否误用了 strip 过的 ELF。
- 若 SHORT_DOWNLOAD 超时，检查串口独占、交叉接线、共地、波特率和 Errors。退出后等待断开确认再连接。1 kHz 上传针对当前 26 路数据核验过，不能由此推断扩大通道数后仍可保持同一帧率。
- 连不上时先让台架进入无驱动状态，再检查串口与供电。不要用增大限流、取消保护或强制使能来排查通信。
