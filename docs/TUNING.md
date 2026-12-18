# MotorLab · 在独立模型中调整双环 PI

适用范围为 Beta 8 新建的独立工程。功率桥始终禁用。只需安装一次[支持包](../README.md)，每个实验独立保存一份 SLX 和 PreRUN.m。旧 Kinco 例程仍使用[原有参数接口](PROJECT.md)。

## 1　先在电脑运行

关闭已打开的 Kinco 例程，在 Simulink 的 **CMFOC 3.1 → 新建虚拟 FOC** 选择空目录，命名为 MotorLab。也可以从支持包目录执行下行命令。

```matlab
CMFOC_New('D:\MyExperiments\MotorLab\MotorLab.slx','foc')
```

选择 **Normal** 并运行。在仿真数据检查器 SDI 中展开 SIM_FRAME，勾选第 4 和第 6 路对比转速。默认目标 60 rpm，运行 1 秒后应接近目标。再勾选第 2、3 路看 q 轴电流跟踪。电机是双机等效 PMSM，惯量及摩擦为估算值。

![顶层与指令](MotorLab.png)

进入 **Offline → Fast → 双环 FOC**。模型创建时复制图形化控制器，之后修改只影响当前工程。电流环周期 50 µs，速度环周期 1 ms。PWM 延迟将计算结果送入下个周期的虚拟对象。

![快环和电机对象](MotorFast.png)

| 通道 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| SIM_FRAME / BOARD_FRAME 前八项 | Id | Iq | Iq* | 轴速 | ia | 目标 | 负载 | 母线 |
| 单位 | A | A | A | rpm | A | rpm | N·m | V |

## 2　修改 PreRUN.m

找到下行，把第一个数从 0.014 调到 0.008，保存脚本，重新运行 Normal。无需手动执行脚本。用 SDI 叠加两次运行的第 4 路，放大起步阶段。只看最终转速很难发现差异。

```matlab
Tune_SpeedKp = CMFOC_Param(0.008,0,0.02);  % 当前值、下限、上限
```

| 参数 | 意义 | 修改后的操作 |
|---|---|---|
| Tune_SpeedKp、Tune_SpeedKi | 速度 PI | 只改当前值可成组应用 |
| Tune_CurrentKpd、Tune_CurrentKid | d 轴 PI | 同上 |
| Tune_CurrentKpq、Tune_CurrentKiq | q 轴 PI | 同上 |
| cfg.Reference、LoadNm、IdRef、BusV | 转速、负载、励磁电流、虚拟电压 | 运行时分开写入。重新连接前恢复构建值，或重新构建 |
| cfg.Port | 电脑实际 COM 号 | 断开后重新切换模式 |
| 电机对象、硬件时序、参数名、界限、模型结构 | 固定配置 | 保存并重新构建、下载配套程序 |

积分系数由模型乘以周期。不要再手动乘一次。新增参数时在 PreRUN.m 用 CMFOC_Param 定义 Tune_ 开头的单精度标量，在 Fast 的 Gain 等模块中直接引用该名称。一个工程最多 24 个。未导出到生成代码的变量无法参与写入。基础模板可参考限幅前的 Tune_Trim。每次只打开一个实验，避免工作区同名变量相互覆盖。

## 3　独立工程的外部模式流程（待实板验证）

1. 保存工程。按[独立工程部署说明](PROJECT.md)构建自己的禁止驱动固件。核对项目名称和 .cm31 下的 ELF、HEX。发布页所附 CM31_M1_XCP 文件仅供 Kinco 双例程使用。
2. 确认现场已停止输出、轴系停稳并具备断电条件后，才可下载匹配程序。关闭占用该串口的工具。选择 **连接并运行**，核对弹窗中的 COM 和工程。这一步不会自动烧录。
3. 先看 BOARD_FRAME 是否更新。编辑当前工程的 PreRUN.m，只改目标参数值，保存后点击 **应用参数**。仅保存文件不会发送 XCP 请求。运行中不要重新执行整份脚本或保存临时块参数到 SLX。
4. 对照 MATLAB 命令窗口和 SDI 的 PARAM_FRAME。第 1 路应为 1，第 2、3 路必须匹配本次参数表编号和请求序号，再核对第 4 路起按名称排序的各项实际值。四个顶层命令独立写入，另查 BOARD_FRAME。
5. 状态 0 表示复位，−1 表示参数表不匹配，−2 表示序号或校验异常，−3 表示越界。持续异常时停止并检查工程、固件和通信，不要连续重发。新会话恢复编译值，需重新应用改动。

工具条入口由支持包提供。CMFOC_Native 只在内存构造预览板卡、串口连接和执行服务。尚未持久注册或验证官方 Monitor & Tune 全流程。[MathWorks 外部模式连接接口](https://www.mathworks.com/help/rtw/ug/set-up-connectivity-between-simulink-and-target-hardware.html)

## 4　离线结果

![生成代码的阶跃响应](Tuning.png)

测试用 MEX 执行生成的 C 和模拟 ADC 调度。0 ms 时六项 PI 同乘 0.97，给定从 60 切换到 120 rpm。500 ms 时负载增加 0.005 N·m，转速最低 116.65 rpm，最终 120 rpm，Iq 约 0.130 A。此图用于验证控制逻辑，不能用来推断串口时延、板端最大频率或真实机械性能。
