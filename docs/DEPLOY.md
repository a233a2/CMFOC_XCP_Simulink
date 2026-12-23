# CMFOC 3.1 · 安装、操作与开发

**2.0.0 附件为禁止驱动诊断版。** 实机试转章节只适用于单独重建且经过验证的可驱动固件。使用诊断版请阅读[板级接口](DRIVERS.md)，不要使用工具条重新构建下载。

新建自定义 SLX 见[独立工程](PROJECT.md)。下文针对 Kinco 例程。

## 电脑端

使用 [完整包](../README.md) 解压到 D:\CM31。只有源码的用户需在根目录用 PowerShell 7 执行 `./fetch.ps1`，它按本版本标签下载 ELF 与 HEX，并比对 SHA-256。已有不同文件时停止，请保留工程并换新目录。

MATLAB 首次执行 `CMFOC_Install('COM10')`。自动检查四项扩展许可，进入相应模型时注册 CMFOC31，分别运行离线验证、生成 ERT 主机文件及校验结构。每个例程独立拥有 build、缓存和日志。默认激活 ABZ。只有 COM 设置写入本包 local 目录，不修改 startup.m 或全局 pathdef。打开例程会更改 Simulink 本次会话的生成目录。退出前可运行 `CMFOC_Uninstall` 移除本包的会话路径，不删除其他项目共享的目标注册。重启 MATLAB 可恢复原会话外的文件生成设置。

安装完成后进入 Examples/ABZ 或 Examples/SMO，在 MATLAB 运行同目录 PreRUN.m，或直接打开 SLX。脚本是独立参数表，工作区 FOC 用于仿真，cfg 还包括串口。手动运行前停止并断开，切换例程先关闭旧模型。开发者可从包根目录运行 `cfg = CMFOC_Config('SMO')` 单独查看配置。旧版根目录 PreRUN.m 已移除。

两份配置的串口号可独立设置。双算法固件共用波特率、编码器计数和极对数，构建时检查三项一致性。其余电机与控制参数分别读取。仍只验证了 Kinco 示例的离线流程。自定义电机需核实采样、保护和控制器参数。下述 PowerShell 和自动测试命令在包根目录执行。

## 断电接线与烧录

仅限 CMFOC 3.1 GD32F527RM。使用 24 V 限流台架，确认接线前切断驱动电源，等待放电。两台 Kinco 200 W、3 极对、2500 线 ABZ，四倍频 10000 计数/圈。核对 J2 与 J32 为同一 M1，J3 与 J33 为同一 M2，经 ABZ 转接板完成 5 V 编码器侧至 3.3 V 信号侧转换。CH343 TX 接 PC11，RX 接 PC10，共地，3.3 V 逻辑，6000000 baud。J10 接 DAPLink 的 SWDIO、SWCLK、NRST、GND。

烧录前准备原程序备份，确认两轴停稳、旧程序输出关闭，防护已安装，再按设备要求供电。使用内置 gd32f527 Flash 驱动的 OpenOCD，包内不含该工具。切勿在旋转中暂停调试器或擦写固件。

```powershell
# 仅检查电脑上的应用与模型
./deploy.ps1 -Example ABZ
# 确认硬件状态后单独运行。覆盖现有 Flash，探测、烧录、校验、复位
./deploy.ps1 -Example ABZ -Flash -OpenOcdRoot 'D:\tools\openocd'
```

ABZ 和 SMO 共用根目录 build/firmware 中的一份固件，-Example 指定要核对的模型，不改变烧录内容。必须看到 Verified OK 并正常退出。未指定 -Flash 时不触碰设备。

## 静止通信检查

保持轴系防护、独立断电手段和现场监护。关闭 SLX 和串口助手。确认 CH343 的 COM 号，独占串口。每行分别执行，上一项通过后再继续。

```matlab
CMFOC_Select('ABZ')
validate_link('idle')
validate_link('virtual')
```

无感例程第一行改为 SMO。也可单独运行 `CMFOC_Verify` 自动执行 ABZ、SMO、ABZ 三轮静止与虚拟检查，每轮结束后都会断开。两项都应保持两路 Pwm 为零，Fault 与 Errors 为零。先核实母线、轴速、PASS 和连接关闭。若校验失败，先核对板上固件、当前例程、端口及其他工程同名路径。不要绕过校验。日志位于 support/所选例程/build。同名文件会被覆盖。

## 手动使用外部模式

按 README 打开任一例程。连接并启动外部模式后，确认两轴停稳、Mode、Lease 和 Load A 全零，再点击应用按钮。脚本 validate_link 已包含应用步骤。Profile 由模型自动填写，不建议手改。任一算法或增益切换会清除 M2 定向结果。运行中改变 Profile 将停止输出，检查故障 10。断开后上次选择失效。

在 SDI 选择 M1_FRAME。第 27 至 29 路应分别为算法编号、Kp、Ki。默认 ABZ 为 1 / 0.014 / 0.36，SMO 为 2 / 0.007 / 0.22。回读不符时禁止启动。虚拟试验将 Speed rpm 设为 ABZ 30 或 SMO 300，Mode 设为 1。检查第 3 路虚拟转速、第 14 路故障、第 15 路 PWM 位图。后两者必须始终为零。结束时 Mode 回零，停止并断开。Mode 0 第 20 路为 LED2 逻辑回读。Mode 1 第 20 路在 ABZ 下为虚拟 ia，在 SMO 下为估速，实际 ia 请看第 8 路。

在模型副本添加监视时，从 Snapshot 输出拉一条分支，连接库中的 Phase AB A，再接 Scope。删除监视时仅删除该分支和新块，保留原有 Snapshot 与 Monitor。外部模式结构改动要同步两套模型并重建。仅在 SDI 隐藏曲线无需重建。

## 限时试验

只有完成上节检查、联轴器固定并有防护、两台抱闸已释放、两轴停稳、人员线缆远离、有人可随时独立断电时才能操作。请确认电源、制动与回生保护满足试验要求。以下命令会使两台轴旋转，可能短暂反转。停止后轴会滑行。

仅在匹配的例程中单独运行一项。有感首次 `validate_link('trial',30)`，无感首次 `validate_link('trial',300)`。试验窗口包括定位，最长 5.5 秒。出现异常立即断电，停稳后查完整 CSV。不要手工续写 Lease，Mode 回零可清除锁存故障。此测试未在 V2 包上重新执行。

## 自定义算法

在独立副本中编辑 PreRUN.m 或模型。速度 Kp 和 Ki 可在停机或同一算法的 Mode 1 虚拟运行时应用，允许范围分别为 (0, 0.02] 和 (0, 0.5]。数值通过边界检查不代表闭环一定稳定。固件将 Ki 乘以 0.001 送入速度环。其余控制参数和模型结构仍需编译。可先执行 `CMFOC_Open('ABZ','normal')` 仿真，再关闭模型。PowerShell 7 下使用 Arm GNU Toolchain 15.2.Rel1 和 MATLAB R2024b。

```powershell
./deploy.ps1 -Example ABZ -Build -Matlab 'D:\MATLAB\R2024b\bin\matlab.exe' -GccRoot 'D:\tools\gcc_arm'
```

此命令生成 ERT、ARM ELF 和 HEX 并校验文件，不烧录。GccRoot 下应有 bin/arm-none-eabi-gcc.exe。成功后根目录 build/firmware 下 ABZ.json 与 SMO.json 成为本次构建的摘要。检查通过再显式执行上面的 -Flash 命令，并重新完成静止、虚拟和限时验证。仅修改 C 时可在已有有效生成物的副本使用 build.ps1 -ReuseCode。恢复发布应用请用原 ZIP 另解压，不要混用本地生成的 ELF 和发布 HEX。

本机摘要用于发现文件错配，无法证明开发者自定义算法可安全上板。修改保护、信号布局或电机参数后需单独验证。

## 通过工具条构建与下载

1. 打开本包模型。工具条由本会话注册。若未显示，进入包根目录执行 `CMFOC_Toolstrip`。同一 MATLAB 会话仅使用一份支持包，换版本建议重新启动 MATLAB。
2. 对照开发的例程修改双环 FOC，先完成离线仿真，保存算法改动。若仅改变临时运行参数或模式，关闭且不保存，再打开原模型。
3. 选择 **CMFOC 3.1 → 构建固件**。程序会关闭已保存的模型、为 ABZ 和 SMO 分别生成 ERT、检查两边 XCP 校验字、编译链接并重新打开原例程。输出位于根目录 build/firmware。两份模型及 CMFOC31_lib.slx 需配套，切勿混用旧版缓存。
4. 只有满足前述烧录条件时才选择 **构建并下载**。仅连接目标板的 DAPLink，工具路径自动读取同目录 PreRUN.m。构建完毕再次核对提示中的 HEX 摘要。默认取消，取消时保留构建文件。确认后执行 deploy.ps1 的探测、写入、校验及复位。此按钮不会启动电机。该路径目前只做了离线构建与取消测试。
5. PreRUN.m 中 OpenOcdRoot 留空时可沿用 MATLAB 的 CMFOC31 首选项，详见[下载工具路径](NATIVE.md#下载工具路径)。切换工具链时可在 MATLAB 使用 `setpref('CMFOC31','gcc','D:\tools\gcc_arm')` 和 `setpref('CMFOC31','openocd','D:\tools\openocd')`。

## 控制器接口

双击离线闭环中的双环 FOC。左侧「测量与给定」链接 Fast inputs，下方 DutyABC 输出前链接 PWM ABC。不同接口采样周期和维度不可混接。

| 库块 | 用途 |
|---|---|
| Phase ADC | 快环第 1、2 路 ia、ib 组成向量，另输出第 3 路母线电压。BSP 已完成电流零偏和单位换算。 |
| Rotor feedback | 第 4、5 路为电角度 rad 和速度 rpm。ABZ 来自底层定位与计数计算，SMO 在观测器处理后使用估算量。 |
| References | 第 6 至 9 路分别为 M1 速度或 M2 Iq 给定、Id 给定、闭环许可、运行标记。 |
| Fast inputs | 合并以上三组，共 9 个 single 输入元素，输出 8 组信号。 |
| PWM ABC | 三相占空比向量，3 个 single，50 μs。固件检查范围和写入窗口后才更新桥臂，仿真接虚拟对象。 |

独立使用分组块时，将同一个 9 元素快环向量并接到各块。它们不会自行读取寄存器。不可将 29 路 M1_FRAME 当作快环采样。当前支持固定接口下的控制算法修改，未实现通用引脚映射、AS5600 或 MT6701 即插即用。
