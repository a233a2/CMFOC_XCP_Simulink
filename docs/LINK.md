# CH343 串口 XCP 验证

本轮硬件为 CMFOC3.1、GD32F527RM、8 MHz 晶振、CH343 COM10 和 DAPLink。MATLAB R2024b Update 6，Windows 端运行原生 XCP on Serial。试验期间两路功率输出均关闭。

## 为什么要同时改时钟和上传方式

- 旧版主频 200 MHz，USART2 使用 50 MHz APB1。6 Mbaud 不能整除。新版采用 192 MHz 内核、48 MHz APB1 和 8 倍过采样，48 MHz / 8 恰好为 6 Mbaud。PWM 仍按 20 kHz 配置，速度环仍为 1 kHz，CPU 每个控制周期从 10000 降为 9600 个时钟。默认 ADC 时钟从约 33.33 降至 32 MHz。
- 每次 1 ms 监控步都提交 DAQ 事件。去掉根输出的重复记录，保留 M1_FRAME 和九个 Scope。根据上传变量，原来的 26 路帧、26 路副本、5 个命令和 24 个 Scope 标量合计 81 个 single。现在共 50 个，每步的信号数据从 324 降至 200 字节，节约约 38%，均未计协议开销。外部模式如需保存数据请使用 SDI 或 CSV。根输出 yout 默认关闭。
- 发送环形缓冲由 2 KiB 扩为 4 KiB。常规 SxI 帧的包头、数据和校验和就绪后才交给 DMA。接收沿用 DMA 和原生 16 位累加校验和，Errors 纳入监控周期漏调度及未服务事件。主机独立检查 Step、时间戳和命令回显。校验和用于检错，未引入私有纠错码或自动重发过期指令。若 XCP 帧长错误、间隔异常或回显缺失，测试判失败。
- 每秒 1000 个样本描述目标的采样时间。显示刷新、主机参数写入耗时和目标采样间隔是不同的量。脚本计时为 MATLAB 调用 set_param 所用时间，包含主机开销，未测从鼠标操作到 PWM 更新的延迟。

## 复现

使用本版同标签的源码、HEX、ELF。按 [部署教程](DEPLOY.md) 生成本机信息并烧录，关闭同名模型，MATLAB 当前目录设为仓库根目录。验证期间勿启动其他控制会话。

```matlab
addpath('models')
validate_link('idle')
validate_link('stream',65)
validate_link('virtual')
```

stream 保持 Mode=0，依次写 Test word 1001～1100，并要求全部出现在 Echo。第二参数为采集秒数，20～300，默认 30。每次运行覆盖 models/build/stream.csv 和同名协议日志。virtual 只驱动板载数学对象。修改 PreRUN.m 中的 Baud 后，须同步生成、编译并烧录。2 Mbaud 无法承载当前 1 kHz 下的完整信号和协议开销，使用旧速率请回退对应旧版。

## 本机结果

2026-12-16，修订前的 6 M 和 4 M 在重复上传中均出现过主机帧错误。去掉重复根输出后，6 Mbaud 连续三轮断开重连分别采集 20840、20726、21013 帧，再做一次 65 s 长测收到 66063 帧。四轮每轮 100 个回显均匹配，Step 连续，最大模型时间间隔 1 ms。长测 set_param 主机计时中位数 6.57 ms，P95 为 7.72 ms。虚拟对象测试 7386 帧。上述均为短时台架实测，未启动功率桥，未测试电机工作时噪声、长线、其他转接器或全天可靠性。

### 追加带载复测

上述无输出验证后，使用同版固件完成了 1200 rpm 对拖通信测试。[完整数据与两次启动保护记录](https://github.com/a233a2/CMFOC_XCP_Simulink/tree/main/docs/current)。
