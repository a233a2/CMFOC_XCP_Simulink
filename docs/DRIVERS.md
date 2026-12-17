# CMFOC 3.1 板级驱动库

在 Simulink 工具条选择 **CMFOC 3.1 → 硬件库**，或在安装后运行 `open_system('CMFOC31_lib')`。从库中拖入 Board 系列块，保留库链接。通道输入使用 uint8，1 对应 M1，2 对应 M2。

![驱动库](Library.png)

## 离线搭建

1. 新建空模型，拖入 Board ADC。用 Constant 分别输入 `uint8(1)` 和 `single([0.2; -0.1; 24])`，接 Display。选择 Normal 运行，依次读到 ia、ib（A）和母线电压（V）。
2. 对 Board ABZ 输入通道、`int32(-20000001)` 和 `uint32(3)`。两个 Display 应分别显示原始四倍频计数和累计 Z 脉冲数。Kinco 2500 线对应每圈 10000 计数。保持整数类型，转成 single 的遥测可能丢失大计数的低位。
3. 对 Board PWM 输入通道和 `single([0.5; 0.5; 0.5])`。Accepted 应为 1。将第一项改成 0.9，应变为 0。Normal 只检查通道及三相比较值比例（各为 0.124 至 0.876，含端点）。
4. Board LED 输入 `uint8(1)` 时逻辑输出为 1，其他值为 0。Normal 不访问引脚。完整例程中 LED2 已连接到 PC13，低电平点亮。

## 代码生成与时序

两套例程的 1 kHz 面板直接使用 Board LED。Mode 0 时第 20 路为 LED 引脚逻辑回读，1 表示亮。断开连接后固件熄灯。Mode 1 时第 20 路恢复为 ABZ 虚拟 ia 或 SMO 估速。

共享的 20 kHz 采样及写入模型由 `tools/cm31_io_model.m` 生成。修改快环连接时编辑该生成脚本，在独立工程副本重新生成、编译并回归。任意顶层模型拖入 PWM 块不会获得写入权限。

- ADC 中断进入 cm31_sample，CM31_Read 读取当前轴校零后的电流、母线电压及 ABZ 数据。ADC 在采样窗口外或通道错误时返回零。
- 控制器和保护逻辑通过后，cm31_submit 只向 CM31_Write 开放一次同轴写入。比较值越界、非数或定时器窗口不合适均拒绝写入。Accepted 不表示桥臂已使能。
- 驱动接口位于 firmware/cm31_io.h 和 cm31_io.c。当前反馈实现为 ABZ，尚未封装 AS5600 或 MT6701。

## 诊断版边界

Beta 5 附件只允许 Mode 0 采集和 Mode 1 虚拟运行，Lease 与 Load A 保持零。两路桥臂 PWM 引脚配置为低电平 GPIO。请勿用工具条默认构建覆盖诊断固件。维护者需保留诊断限制时，在 PowerShell 7 中执行下列构建，替换为实际安装路径。

```powershell
./build.ps1 -NoDrive -Matlab 'D:\MATLAB\R2024b\bin\matlab.exe' -GccRoot 'D:\tools\gcc_arm'
```

下载前使用 flash.ps1 的 -RequireNoDrive 检查本地清单和文件。诊断版与可驱动版的模型校验字一致。工具条状态反映本地文件，无法证明板内当前固件身份。实机验证进度见[验证记录](VERIFY.md)。
