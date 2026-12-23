%% CMFOC31 · 同一份模型切换电机。保存后运行 Normal；实板改机型要重新构建。
motor = 'DengFOC2208';               % 可选 DengFOC2208、Kinco200W、Custom
coupled = false;                     % 两机机械联轴才填 true，独立电机保持 false
cfg.Target = 'Virtual';              % Virtual 仿真，AS5600Read / ABZRead 禁驱，AS5600Drive 单轴，ABZDrive 单轴或对拖
cfg.Continuous = false;              % 原生驱动连续运行，true 取消闭环时长上限，保留定位超时和通信保护
cfg.PiPercent = 0;                   % ABZDrive 在线 PI 相对编译初值的允许偏差 [%]，0 锁定，整数 1~10
cfg.Start.AlignA = 0.70;             % 定位电流 [A]，更换电机须重新核定
cfg.Start.TripA = 1.0;               % 实机相电流保护 [A]
cfg.Start.SingleRpm = 30;            % 单轴短测转速 [rpm]
cfg.Start.PairMin = 180;             % 对拖最低转速 [rpm]
cfg.Start.PairMax = 300;             % 对拖最高转速 [rpm]
cfg.Start.LoadMax = 0.20;            % 制动电流限幅 [A]
cfg.Start.SingleMs = 5500;           % 单轴短测保护上限 [ms]
cfg.Start.PairMs = 10000;            % 对拖短测保护上限 [ms]
cfg.Port = CMFOC_Port();             % 跟随安装端口，也可直接填 'COM10'
OpenOcdRoot = '';                   % 留空自动查找，也可填 'D:\Tools\openocd'（含 bin 的根目录，支持相对本文件的路径）
cfg.Baud = 6000000;                  % 外部模式串口 [baud]
cfg.Axis = 1;                        % M1 触发 ADC 快环
cfg.PwmHz = 20000;                   % PWM 载波 [Hz]
cfg.FastHz = 20000;                  % 电流环频率 [Hz]
cfg.DeadtimeNs = 500;                % 死区 [ns]
cfg.Reference = 300;                 % M1 速度给定 [rpm]
cfg.LoadA = 0.05;                    % M2 制动电流幅值 [A]，转矩约 1.5*p*磁链*Iq
cfg.BusV = 24;                       % Normal 仿真母线 [V]

%% M1 电机 · Custom 从下列参数开始编辑。DengFOC 为估算初值。
FOC.PolePairs = 7;                   % 极对数
FOC.Rs = 7.8;                        % 相电阻 [Ω]
FOC.Ld = 4.25e-3;                    % d 轴电感 [H]
FOC.Lq = 4.25e-3;                    % q 轴电感 [H]
FOC.Flux = 0.0055;                   % 永磁体磁链 [Wb]
FOC.Inertia = 2.5e-6;                % 单台转子惯量 [kg·m²]
FOC.Drag = 1.5e-5;                   % 黏性摩擦 [N·m·s/rad]
FOC.Counts = 4096;                   % 单圈计数，用于仿真编码器量化
kp = 0.0019;                         % 速度比例 [A/rpm]
ki = 0.20;                           % 速度积分 [A/(rpm·s)]
bw = 200;                            % 电流 PI 设计带宽 [Hz]
FOC.Speed.IqMax = 1;                 % M1 转矩电流限幅 [A]
FOC.MaxRpm = 800;                    % 最大给定 [rpm]
FOC.Ramp = 1800;                     % 速度斜坡 [rpm/s]
if strcmp(cfg.Target,'AS5600Drive')
    cfg.Reference = cfg.Start.SingleRpm; % 启动速度 [rpm]
    cfg.LoadA = 0;                   % 独立 M1，禁用 M2
    cfg.Start.AlignA = 0.025;        % 低惯量空载定位电流 [A]，仅离线验证
    kp = 0.00045;                    % J5 速度比例 [A/rpm]
    ki = 0.008;                      % J5 速度积分 [A/(rpm·s)]
end
if strcmpi(motor,'Kinco200W')
    FOC.PolePairs = 3;               % Kinco 极对数
    FOC.Rs = 0.8;                    % 相电阻 [Ω]
    FOC.Ld = 7.3279e-4;              % d 轴电感 [H]
    FOC.Lq = 7.4472e-4;              % q 轴电感 [H]
    FOC.Flux = 11.9557/(sqrt(3)*2*pi*1000*FOC.PolePairs/60); % 磁链 [Wb]
    FOC.Inertia = 2.645e-5;          % 单台转子惯量 [kg·m²]
    FOC.Drag = 3.1136e-4;            % 黏性摩擦 [N·m·s/rad]
    FOC.Counts = 10000;              % ABZ 2500 线四倍频
    kp = 0.014;                      % 速度比例
    ki = 0.36;                       % 速度积分
    bw = 600;                        % 电流带宽 [Hz]
    FOC.Speed.IqMax = 2.2;           % M1 电流限幅 [A]
    FOC.MaxRpm = 1500;               % 最大给定 [rpm]
    FOC.Ramp = 600;                  % 速度斜坡 [rpm/s]
end

%% M2 只做电流环，默认与 M1 同型号。异型号在复制后逐项覆盖。
FOC.M2 = FOC;                        % 复制电气及机械参数，两台各一份
FOC.M2.IqMax = FOC.Speed.IqMax;      % M2 制动电流限幅 [A]
FOC.LoadRamp = 1;                    % 制动电流变化率 [A/s]
FOC.Coupled = coupled;               % 机械连接只由台架配置决定
FOC.BusV = cfg.BusV;                 % 仿真电源 [V]
FOC.Timing.Fast = 1/cfg.FastHz;      % 电流环周期 [s]
FOC.Timing.Speed = 0.001;            % 速度环周期 [s]
FOC.Speed.IntegralMax = FOC.Speed.IqMax; % 积分上限 [A]
FOC.Speed.IntegralMin = -FOC.Speed.IqMax;% 积分下限 [A]
FOC.Speed.IqFeedforward = 0;         % 速度环前馈 [A]
FOC.Current.VoltageLimit = 10.5;     % 单轴电压上限 [V]
FOC.Current.MaxDutySpread = 0.75;    % 最大占空比差
FOC.M2.Current = FOC.Current;        % M2 电压与调制限制
FOC.Protect.PhaseTripA = 3;          % 任一相瞬时保护 [A]
FOC.Protect.OverloadA = 1.25*FOC.Speed.IqMax; % 矢量过载 [A]
FOC.Protect.OverloadMs = 80;         % 持续过载 [ms]
FOC.Protect.StallA = 0.8*FOC.Speed.IqMax; % 堵转电流 [A]
FOC.Protect.StallRpm = 35;           % 堵转低速区 [rpm]
FOC.Protect.StallMs = 350;           % 堵转时间 [ms]
FOC.Protect.SpeedTripRpm = FOC.MaxRpm+300; % 超速阈值 [rpm]
FOC.Protect.BusMinV = 18;            % 欠压 [V]
FOC.Protect.BusMaxV = 26;            % 过压 [V]
cfg.Motor = FOC;                     % 传给同目录 SLX，开关只在顶层操作
CMFOC_CheckDual(cfg,motor);

%% 速度 PI 和两套电流 PI。CMFOC_Param 的三个数为初值、下限、上限。
Tune_SpeedKp = CMFOC_Param(kp,0,0.05); % M1 速度 Kp
Tune_SpeedKi = CMFOC_Param(ki,0,1);    % M1 速度 Ki
Tune_CurrentKpd = CMFOC_Param(2*pi*bw*FOC.Ld,0,20); % M1 d 轴 Kp
Tune_CurrentKid = CMFOC_Param(2*pi*bw*FOC.Rs,0,20000); % M1 d 轴 Ki
Tune_CurrentKpq = CMFOC_Param(2*pi*bw*FOC.Lq,0,20); % M1 q 轴 Kp
Tune_CurrentKiq = CMFOC_Param(2*pi*bw*FOC.Rs,0,20000); % M1 q 轴 Ki
Tune_M2Kpd = CMFOC_Param(2*pi*bw*FOC.M2.Ld,0,20); % M2 d 轴 Kp
Tune_M2Kid = CMFOC_Param(2*pi*bw*FOC.M2.Rs,0,20000); % M2 d 轴 Ki
Tune_M2Kpq = CMFOC_Param(2*pi*bw*FOC.M2.Lq,0,20); % M2 q 轴 Kp
Tune_M2Kiq = CMFOC_Param(2*pi*bw*FOC.M2.Rs,0,20000); % M2 q 轴 Ki
