%% CMFOC 3.1 独立模型，修改后保存。仿真与编译均自动读取本文件。
cfg.Port = 'COM10';       % CH343 串口号，按设备管理器修改
OpenOcdRoot = '';                   % 留空自动查找，也可填 'D:\Tools\openocd'（含 bin 的根目录，支持相对本文件的路径）
cfg.Baud = 6000000;       % XCP 串口波特率
cfg.Axis = 1;             % 快环触发与采样轴，1 为 M1，2 为 M2
cfg.PwmHz = 20000;        % PWM 定时器载波频率 [Hz]，10000 或 20000
cfg.FastHz = 20000;       % 本例程固定 20 kHz
cfg.DeadtimeNs = 500;     % 定时器死区 [ns]，100～1500，诊断版输出禁用
cfg.Reference = 60;       % 目标转速 [rpm]，仿真范围 0～1200
cfg.LoadNm = 0;           % 恒定负载转矩 [N·m]，0～0.08
cfg.IdRef = 0;            % d 轴参考电流 [A]，−0.5～0.5
cfg.BusV = 24;            % 虚拟母线电压 [V]，12～36
assert(cfg.FastHz==20000 && cfg.PwmHz==20000,'本控制器要求 20 kHz。');

%% Kinco 200 W 双机等效对象，以下参数修改后需重新构建
FOC.PolePairs = 3;                 % 极对数
FOC.Rs = 0.8;                      % 每相电阻 [Ω]
FOC.Ld = 7.3279e-4;                % d 轴电感 [H]
FOC.Lq = 7.4472e-4;                % q 轴电感 [H]
FOC.Ke = 11.9557;                  % 线间峰值反电势 [V/krpm]
FOC.Flux = FOC.Ke/(sqrt(3)*2*pi*1000*FOC.PolePairs/60); % 永磁磁链 [Wb]
FOC.Inertia = 2*2.6450e-5;         % 两台电机的估算总惯量 [kg·m²]，仅虚拟对象
FOC.Drag = 2*3.1136e-4;            % 估算总粘性摩擦 [N·m·s/rad]，仅虚拟对象
FOC.Timing.Fast = 50e-6;           % 快环 20 kHz [s]
FOC.Timing.Speed = 1e-3;           % 速度环 1 kHz [s]

FOC.Speed.IqFeedforward = 0;        % 前馈电流 [A]
FOC.Speed.IqMax = 2.9;              % 速度环输出限幅 [A]
FOC.Speed.IntegralMin = -0.65;      % 积分下限 [A]
FOC.Speed.IntegralMax = 2.75;       % 积分上限 [A]
FOC.Current.VoltageLimit = 10.5;    % dq 轴电压限幅 [V]
FOC.Current.MaxDutySpread = 0.75;   % 最大占空比差
cfg.Motor = FOC;
assert(all(isfinite([FOC.Ld FOC.Lq FOC.Inertia])) && min([FOC.Ld FOC.Lq FOC.Inertia])>0);

%% 以下六项为快环可调参数，参数顺序由字段名排序。积分系数由模型乘以各环周期。
Tune_SpeedKp = CMFOC_Param(0.014,0,0.02);                % 速度比例 [A/rpm]
Tune_SpeedKi = CMFOC_Param(0.36,0,0.5);                  % 速度积分 [A/(rpm·s)]
Tune_CurrentKpd = CMFOC_Param(2*pi*600*FOC.Ld,0,8);      % d 轴比例 [V/A]
Tune_CurrentKid = CMFOC_Param(2*pi*600*FOC.Rs,0,8000);   % d 轴积分 [V/(A·s)]
Tune_CurrentKpq = CMFOC_Param(2*pi*600*FOC.Lq,0,8);      % q 轴比例 [V/A]
Tune_CurrentKiq = CMFOC_Param(2*pi*600*FOC.Rs,0,8000);   % q 轴积分 [V/(A·s)]
