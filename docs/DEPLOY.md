# CMFOC 3.1 · 安装、操作与开发

## 电脑端

使用 [完整包](../README.md) 解压到 D:\CM31。只有源码的用户需在根目录用 PowerShell 7 执行 `./fetch.ps1`，它按两个固定标签下载 ELF 与 HEX，并比对 SHA-256。已有不同文件时停止，请保留工程并换新目录。

MATLAB 首次执行 `CMFOC_Install('COM10')`。自动检查四项扩展许可，进入相应模型时注册 CMFOC31，分别运行离线验证、生成 ERT 主机文件及校验结构。每个例程独立拥有 build、缓存和日志。默认激活 ABZ。只有 COM 设置写入本包 local 目录，不修改 startup.m 或全局 pathdef。打开例程会更改 Simulink 本次会话的生成目录。退出前可运行 `CMFOC_Uninstall` 移除本包的会话路径，不删除其他项目共享的目标注册。重启 MATLAB 可恢复原会话外的文件生成设置。

在 MATLAB 根目录运行 `cfg = PreRUN('SMO')` 查看指定参数。运行 `CMFOC_Select('ABZ')` 会选择有感例程并加载 FOC，`cfg = PreRUN` 使用当前选择。端口号只在主机生效。PowerShell 与 MATLAB 当前目录都设为此支持包根目录。

## 断电接线与烧录

仅限 CMFOC 3.1 GD32F527RM。使用 24 V 限流台架，确认接线前切断驱动电源，等待放电。两台 Kinco 200 W、3 极对、2500 线 ABZ，四倍频 10000 计数/圈。核对 J2 与 J32 为同一 M1，J3 与 J33 为同一 M2，经 ABZ 转接板完成 5 V 编码器侧至 3.3 V 信号侧转换。CH343 TX 接 PC11，RX 接 PC10，共地，3.3 V 逻辑，6000000 baud。J10 接 DAPLink 的 SWDIO、SWCLK、NRST、GND。

烧录前准备原程序备份，确认两轴停稳、旧程序输出关闭，防护已安装，再按设备要求供电。使用内置 gd32f527 Flash 驱动的 OpenOCD，包内不含该工具。切勿在旋转中暂停调试器或擦写固件。

```powershell
# 仅检查电脑上的应用与模型
./deploy.ps1 -Example ABZ
# 确认硬件状态后单独运行。覆盖现有 Flash，探测、烧录、校验、复位
./deploy.ps1 -Example ABZ -Flash -OpenOcdRoot 'D:\tools\openocd'
```

SMO 使用同一命令，将 ABZ 替换为 SMO。必须看到 Verified OK 并正常退出。未指定 -Flash 时不触碰设备。

## 静止通信检查

保持轴系防护、独立断电手段和现场监护。关闭 SLX 和串口助手。确认 CH343 的 COM 号，独占串口。每行分别执行，上一项通过后再继续。

```matlab
CMFOC_Select('ABZ')
validate_link('idle')
validate_link('virtual')
```

无感固件第一行改为 SMO。两项都应保持两路 Pwm 为零，Fault 与 Errors 为零。先核实母线、轴速、PASS 和连接关闭。若校验失败，先核对板上固件、当前例程、端口及其他工程同名路径。不要绕过校验。日志位于 Examples/所选例程/build。同名文件会被覆盖。

## 限时试验

只有完成上节检查、联轴器固定并有防护、两台抱闸已释放、两轴停稳、人员线缆远离、有人可随时独立断电时才能操作。请确认电源、制动与回生保护满足试验要求。以下命令会使两台轴旋转，可能短暂反转。停止后轴会滑行。

仅在匹配的例程中单独运行一项。有感首次 `validate_link('trial',30)`，无感首次 `validate_link('trial',300)`。试验窗口包括定位，最长 5.5 秒。出现异常立即断电，停稳后查完整 CSV。不要手工续写 Lease，Mode 回零可清除锁存故障。此测试未在 V2 包上重新执行。

## 自定义算法

在独立副本中编辑 PreRUN.m 或模型。模型结构与控制参数仍需编译。可先执行 `CMFOC_Open('ABZ','normal')` 仿真，再关闭模型。PowerShell 7 下使用 Arm GNU Toolchain 15.2.Rel1 和 MATLAB R2024b。

```powershell
./deploy.ps1 -Example ABZ -Build -Matlab 'D:\MATLAB\R2024b\bin\matlab.exe' -GccRoot 'D:\tools\gcc_arm'
```

此命令生成 ERT、ARM ELF 和 HEX 并校验文件，不烧录。GccRoot 下应有 bin/arm-none-eabi-gcc.exe。成功后对应目录 build/firmware/local.json 成为本次构建的摘要。检查通过再显式执行上面的 -Flash 命令，并重新完成静止、虚拟和限时验证。仅修改 C 时可在已有有效生成物的副本使用 build.ps1 -ReuseCode。恢复发布应用请用原 ZIP 另解压，不要混用本地生成的 ELF 和发布 HEX。

本机摘要用于发现文件错配，无法证明开发者自定义算法可安全上板。修改保护、信号布局或电机参数后需单独验证。
