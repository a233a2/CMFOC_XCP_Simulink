# DualFOC · Kinco ABZ 台架短测

## 使用边界

默认的 **Monitor & Tune** 使用虚拟电机，真实桥臂关闭。以下专用流程会使轴系转动。只用于两台 Kinco SMC60S-0020-30ABK-3DSH-(5) 联轴、每台 3 极对、ABZ 转接板 2500 线四倍频、24 V / 5 A 的已核对台架。禁止将此配置用于独立两轴或其他电机。电源限流不能代替相电流保护。

先断电检查相线、编码器轴对应及适配板供电。确保两机与联轴器固定、防护就位、抱闸可释放、人员与线缆远离，并安排现场人员可立即断电。调试器只接一块板。下载前先确认旧固件已停止输出、轴已停稳。禁止运行中拔插或操作联轴器。

## 1　准备独立副本

在支持包根目录运行 `CMFOC_Install('COM10','dual')`。按实际端口替换 COM10。先完成 [Normal 和 Monitor & Tune](NATIVE.md)。每种镜像单独复制一份 DualFOC.slx 与 PreRUN.m，SLX 保持原名。只打开其中一份。勿复制 .cm31 缓存。

在禁驱实采副本的 PreRUN.m 修改对应行，去掉两行台架设置前的注释符。保持两个滑块为 0。

```matlab
motor = 'Kinco200W';
coupled = true;
cfg.KincoBench = true;
cfg.KincoDrive = false;
cfg.Reference = 30;
cfg.LoadA = 0;
```

完成修改再打开模型。在支持包根目录运行下列命令，取得本次构建的 HEX 文件路径和摘要。

```matlab
addpath(fullfile(pwd,'tools'))
m = 'DualFOC';
CMFOC_Project('native',m)
CMFOC_Project('verify',m)
b = fullfile(fileparts(get_param(m,'FileName')),'.cm31',m);
stamp = jsondecode(fileread(fullfile(b,'stamp.json')));
disp(fullfile(b,'DualFOC.hex'))
disp(stamp.noDrive)
disp(stamp.hex)
```

## 2　禁止驱动采集

确认 noDrive 为 1。PowerShell 7 切到支持包根目录。按实际路径与刚刚显示的摘要替换下列字符串。OpenOCD 需支持 GD32F527。烧录会覆盖旧程序并复位。

```powershell
./tools/flash_project.ps1 -OpenOcdRoot 'OpenOCD根目录' -Hex '完整HEX路径' -Expected '本次64位摘要'
```

看到 Verified OK 后在 MATLAB 执行 `kinco_trial('idle',stamp.hex)`。检查母线 22–26 V、停稳时速度与 ia 接近零、故障码为 0。任一异常先停止排查。脚本会保存数据至模型旁 .cm31/runs。每档结束均关闭模型，不保存临时开关和参数，重新打开相同文件再做下一档。

## 3　实机分级短测

在另一份新副本沿用上述参数，仅将 KincoDrive 改为 true。重新执行第 1 节构建命令，确认 noDrive 为 0。新生成的驱动版只用于下述测试。普通下载入口会拒绝它。

```powershell
./tools/flash_kinco_bench.ps1 -OpenOcdRoot 'OpenOCD根目录' -Hex '驱动版完整HEX路径' -Expected '驱动版本次64位摘要'
```

确认 Verified OK。每次只在 MATLAB 输入一条命令。不能仅凭 XCP 握手判断镜像类型。脚本核对本地摘要，无法代替烧录回读。

| 逐项执行 | 检查 |
|---|---|
| `kinco_trial('ready',stamp.hex)` | 待机采集，轴静止，无故障。 |
| `kinco_trial('trial',stamp.hex)` | M1 定位、扫角和 30 rpm 闭环。状态应进入 8。 |
| `kinco_trial('align',stamp.hex)` | M1 关闭，M2 单独定位，会带动轴转动。状态应到 9。 |
| `kinco_trial('dyno',stamp.hex)` | 同一次上电且定位成功后，240 → 300 → 240 rpm。M2 分别施加 0.1 和 0.2 A。 |
| `kinco_trial('repeat',stamp.hex)` | 停稳后复测 30 rpm。 |

每档都要确认轴已停止、输出关闭，检查数据中的状态和反馈再继续。异常振动、保护、通信中断或速度异常立即断电。断电或重新烧录会清除定位。不得在运行中重刷。测试结束后恢复默认禁驱镜像。

实机速度环 1 kHz，两路电流环各 20 kHz。电流环和速度环来自 SLX，固件负责错峰 ADC、定位、方向、斜坡、联锁及保护。M2 加载开关关闭时制动给定回零，对拖运行期间仍维持零电流控制。仅在整机停机后关闭两路输出。单轴短测上限 5.5 s，对拖 10 s，定位 0.70 A，相电流保护 1 A。主机须持续发送有效序号，400 ms 超时停机。台架版固定试验增益。

## 4　读取结果

停止后使用模型里的波形按钮打开 SDI。CSV 第一列为时间，其后八列依次是转速给定、ABZ 转速、M1 Iq、M1 ia、M2 Iq 给定、M2 Iq、M1 Id、故障码。最后四列为 ADC 步数、快环峰值耗时、控制状态和母线电压。M2 制动记负。电流无法代替转矩传感器读数。

状态 1 待机、3 定位、4 扫角、8 闭环、9 完成、10 保护。故障 1–11 依次为采样、母线、相过流、驱动器、时序、定位、编码器、超速、心跳、非法指令、温度。故障可能随停机清除，请查看整段数据。
