# DualFOC · 读取双路编码器与调整 PI

适用于 hardware/v2 的 2.1.0-dev.4 源码。正式版 2.0.0 安装包不含这些功能。开发版已做离线验证，原生桌面下载、串口实时记录、PI 生效时延和实机稳定性待验收。

## 在同一份 PreRUN.m 中选择目标

打开 Examples/DualFOC 中的 PreRUN.m。一次只填写一个目标，保持两个开关关闭。更换目标、编码器分辨率、参数范围或监视点后需保存、重新构建，并使用匹配的目标程序。Normal 始终使用仿真模型。

| cfg.Target | 实际输入 | 桥臂 |
|---|---|---|
| Virtual | 仿真电机 | 禁止输出 |
| AS5600Read | J5、J6 的 AS5600 机械角和磁场状态，控制环仍在运行仿真电机 | 禁止输出 |
| ABZRead | 两路 ABZ 机械角和原始计数 | 禁止输出 |
| ABZDrive | 两轴 ABZ 受限短测 | 可驱动，需单独确认下载 |

### 查看角度

1. 诊断时设置 cfg.PiPercent = 0，选择 AS5600Read 或 ABZRead。ABZ 的 FOC.Counts 与 FOC.M2.Counts 应填四倍频后的每圈计数。AS5600 固定使用 4096，不依赖仿真电机的 Counts。
2. 保存 PreRUN.m 和模型。只做离线检查时，在打开模型后执行下列两行，无需连接硬件。

    CMFOC_Project('native','DualFOC')
    CMFOC_Project('normal','DualFOC')

3. 实机验收时需使用同次构建的禁驱程序，通过硬件选项卡的 Monitor & Tune 进入外部模式。读取角度无需打开电机开关。核对编译输出为 NO DRIVE。连接成功本身无法证明板上程序已禁驱。
4. 在 SDI 按 M1、M2 和编码器名称查看。停止后点击模型顶层“全部信号”。四列齐全时上图显示两路机械角，下图显示两路状态或计数。若另有自选信号，前四个新增记录点优先实时展开，完整采集表在停止后解析。当前模板的两种 Read 模式各占用四槽，还能新增七路。
5. AS5600Read 中仅名称带 AS5600 的角度和状态来自实际传感器。原速度和电流曲线来自仿真对象。每 10 ms 最多读一个 I²C 端口，交替采样，单轴设计约 50 Hz。连续重复角度值属于保持上一采样。不能用此通道直接闭合高速电流环。

AS5600 状态 32 代表检测到磁体且强弱标志未触发。64 代表通信失败，128 代表尚无读数。其他状态按磁场标志检查，非 32 的角度为 −1°。重新连接会清除上一会话读数。ABZ 角度相对于计数器参考点，范围为 [0, 360) 度，不代表绝对零位或转子电角度。原始计数经 single 上传，绝对值超过 2^24 后可能丢失个位精度。

## 通过“应用参数”调整 PI

仅适用于原生 ABZDrive。当前开发版默认锁定，未进行带电调参。数值范围约束无法保证特定电机的闭环稳定性。

1. 构建前在 PreRUN.m 设定 cfg.PiPercent。0 锁定，整数 1 至 10 表示相对编译初值的百分比。修改这一项需要重建。
2. 建立原生会话后只改 PreRUN.m 中的 PI 数值并保存。例如将 Tune_SpeedKp 的第一项从 kp 改为 kp*1.02。不要重新运行 PreRUN，也不要改上下限、目标、端口或电机对象。
3. 点击 CMFOC 工具栏“应用参数”。主机校验全部十项，将新值交给原续期定时器，不写电机开关、速度给定和负载。重复调节的允许范围始终以构建初值为中心。初值为零的增益仍锁定为零。
4. 排队提示仅说明主机接受。检查 PARAM_FRAME 前三项为状态 1、当前表编号和变化的序号，再核对第 4 至 13 列的增益。列顺序可在 MATLAB 执行下列命令查看。

    [~,schema] = CMFOC_Project('config',fileparts(get_param(bdroot,'FileName')));
    disp(table((4:3+numel(fieldnames(schema)))',fieldnames(schema)))

5. 参数超限时主机整组拒绝。板端另行校验范围，拒绝时状态为 −3，原生会话可能进入故障。停机后恢复 PreRUN 初值或用新参数重新构建。在线修改不写 Flash，也不延长台架短测时间。

## 离线回归

R2024b 从仓库根目录执行 addpath('tests','tools')，然后分别运行 encoder_smoke、encoder_sdi_smoke、pi_smoke、watch_smoke(true) 和 dual_foc_smoke。测试使用副本，不执行下载。C11 下分别编译 tests/encoder_read_test.c、tests/kinco_sequence_test.c 和 tests/pi_test.c。最后一项增加 -Itests/pi_fixture，分别测试不定义宏和 -DCM31_PI_PERCENT=5。测试夹具仅供主机测试。
