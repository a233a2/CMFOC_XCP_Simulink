%% DengFOC 2208 KV130 | M1 单轴有感 FOC，Normal 为仿真，External 只读采样并计算
% 本版没有桥臂使能路径。电机参数沿用早期样机估算，电流值是仿真初值，不能当作额定值。
cfg.Port = 'COM10';                  % CH343 端口
OpenOcdRoot = '';                   % 留空自动查找，也可填 'D:\Tools\openocd'（含 bin 的根目录，支持相对本文件的路径）
cfg.Baud = 6000000;                  % XCP 串口波特率
cfg.Axis = 1;                        % M1 电流采样，AS5600 固定 J5
cfg.PwmHz = 20000;                   % 定时器频率 [Hz]
cfg.FastHz = 20000;                  % 电流环 [Hz]
cfg.DeadtimeNs = 500;                % 定时器死区 [ns]，实板禁止输出
cfg.Reference = 300;                 % 目标转速 [rpm]
cfg.LoadNm = 0.025;                  % 仿真阻力矩 [N·m]，实板无负载电机
cfg.IdRef = 0;                       % 励磁电流 [A]
cfg.BusV = 24;                       % 仿真母线 [V]，实板取 ADC

%% 单台电机，机械参数及磁链为估算初值
FOC.PolePairs = 7;                   % 极对数
FOC.Rs = 7.8;                        % 每相定子电阻 [Ω]
FOC.Ld = 4.25e-3;                    % d 轴电感 [H]
FOC.Lq = 4.25e-3;                    % q 轴电感 [H]
FOC.Flux = 0.00550;                  % 永磁磁链 [Wb]
FOC.Inertia = 2.5e-6;                % 单转子惯量 [kg·m²]
FOC.Drag = 1.5e-5;                   % 黏性摩擦系数 [N·m·s/rad]
FOC.Timing.Fast = 1/cfg.FastHz;      % 内环周期 [s]
FOC.Timing.Speed = 0.001;            % 外环及编码器名义更新周期 [s]
FOC.LoadStart = 0.4;                 % 仿真加载时刻 [s]
FOC.LoadRiseMs = 15;                 % 加载、卸载的斜坡时间 [ms]，0 为瞬时阶跃
FOC.LoadEnd = 0.7;                   % 仿真卸载时刻 [s]

%% 编码器与启动。读到的静态机械角不能直接作为电角零位。
FOC.Encoder.Direction = 1;           % 角度方向，仅允许 +1 或 -1，实板待标定
FOC.Encoder.ZeroCount = 0;           % 电角零位对应的 AS5600 原始计数 [0…4095]，待标定
FOC.Encoder.FilterMs = 0.4;          % 差分测速低通时间常数 [ms]
FOC.Start.RampRpmPerSec = 1800;      % 转速给定斜坡 [rpm/s]
FOC.Start.MaxRpm = 800;              % 最高给定 [rpm]

%% 电流与保护。停机修改，再重新构建。禁止在线放宽保护。
FOC.Speed.IqMax = 1.0;               % q 轴电流指令限幅 [A]，调节负载能力
FOC.Speed.IntegralMax = 0.95;        % 速度积分上限 [A]
FOC.Speed.IntegralMin = -0.95;       % 速度积分下限 [A]
FOC.Speed.IqFeedforward = 0;         % 电流前馈 [A]
FOC.Current.IdMax = 0.5;             % d 轴指令绝对上限 [A]
FOC.Current.VoltageLimit = 9.5;      % dq 轴电压限幅 [V]
FOC.Current.MaxDutySpread = 0.75;    % 最大占空比差
FOC.Protect.PhaseTripA = 3.0;        % 1 瞬时相电流峰值 [A]，三相任一达到即锁存
FOC.Protect.OverloadA = 1.25;        % 2 持续过载电流矢量幅值 [A]
FOC.Protect.OverloadMs = 80;         % 过载持续时间 [ms]
FOC.Protect.StallA = 0.8;            % 3 堵转判据的电流幅值 [A]
FOC.Protect.StallRpm = 35;           % 堵转判据的低速区 [rpm]
FOC.Protect.StallMs = 350;           % 持续堵转时间 [ms]
FOC.Protect.SpeedTripRpm = 1100;     % 4 超速保护 [rpm]
FOC.Protect.BusMinV = 18;            % 5 欠压保护 [V]
FOC.Protect.BusMaxV = 26;            % 5 过压保护 [V]
FOC.Protect.EncoderTimeoutMs = 5;    % 6 编码器无新数据超时 [ms]，磁场异常立即锁存
% 7 采样或指令非有限。排除原因后重新开始仿真或新建 XCP 会话。

%% 调节器。只改下列参数的第一个值可使用“应用参数”。
Tune_SpeedKp = CMFOC_Param(0.0019,0,0.02); % 速度比例 [A/rpm]
Tune_SpeedKi = CMFOC_Param(0.20,0,0.5);   % 速度积分 [A/(rpm·s)]
Tune_CurrentKpd = CMFOC_Param(5.3,0,8);    % d 轴比例 [V/A]
Tune_CurrentKid = CMFOC_Param(6500,0,8000);% d 轴积分 [V/(A·s)]
Tune_CurrentKpq = CMFOC_Param(5.3,0,8);    % q 轴比例 [V/A]
Tune_CurrentKiq = CMFOC_Param(6500,0,8000);% q 轴积分 [V/(A·s)]
cfg.Motor = FOC;
CMFOC_CheckM1(cfg);
