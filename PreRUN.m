function cfg=PreRUN(profile)
% 公共设置。打开例程会自动选择配置。可用 PreRUN('ABZ') 检查数值。
if nargin==0
    profile=getappdata(0,'CMFOC31Example');
    assert(~isempty(profile),'请先运行 CMFOC_Select 或打开对应模型。');
end
profile=upper(char(profile));
assert(ismember(string(profile),["ABZ","SMO"]),'配置应为 ABZ 或 SMO。');
smo=strcmp(profile,'SMO');
% CMFOC3.1 | M1 调速 / M2 加载，Kinco 200W 对拖台。速度 Kp、Ki 停机应用，其余控制参数修改后重建并烧录。
cfg.Port = CMFOC_Port();          % 两个例程共用。运行 CMFOC_Port('COM7') 后重开模型。
cfg.Baud = 6000000;                % CH343 波特率，APB1 为 48 MHz，主机与固件必须一致
assert(ismember(cfg.Baud,[2000000 3000000 4000000 6000000]));
cfg.CPR = 10000;                   % 编码器 2500 线，正交四倍频
cfg.PolePairs = 3;                 % 极对数
cfg.Rs = 0.8;                      % 每相电阻 [Ω]
cfg.Ld = 7.3279e-4;                % d 轴电感 [H]
cfg.Lq = 7.4472e-4;                % q 轴电感 [H]
cfg.Ke = 11.9557;                  % 线间峰值反电势 [V/krpm]
cfg.Flux = cfg.Ke/(sqrt(3)*2*pi*1000*cfg.PolePairs/60); % 永磁磁链 [Wb]
cfg.Inertia = 2*2.6450e-5;         % 两台电机的估算总惯量 [kg·m²]，仅虚拟对象
cfg.Drag = 2*3.1136e-4;            % 估算总粘性摩擦 [N·m·s/rad]，仅虚拟对象
cfg.Timing.Fast = 50e-6;           % 快环 20 kHz [s]
cfg.Timing.Speed = 1e-3;           % 速度环 1 kHz [s]
% 速度环按算法分别整定，保持两种配置的字段顺序相同。
if smo
    kp=0.007;        % SMO 速度比例增益
    ki=0.22;         % SMO 速度积分增益
    limit=2.85;      % 积分上限 [A]
    voltage=10.9;    % 轴电压上限 [V]
else
    kp=0.014;        % ABZ 速度比例增益
    ki=0.36;         % ABZ 速度积分增益
    limit=2.75;      % 积分上限 [A]
    voltage=10.5;    % 轴电压上限 [V]
end
cfg.Speed.Kp = kp;              % 比例 [A/rpm]
cfg.Speed.Ki = ki;              % 积分 [A/(rpm·s)]
cfg.Speed.IqFeedforward = 0;       % 摩擦前馈 [A]
cfg.Speed.IqMax = 2.90;            % 速度环电流上限 [A]
cfg.Speed.IntegralMin = -0.65;     % 积分下限 [A]
cfg.Speed.IntegralMax = limit;      % 积分上限 [A]
cfg.Current.BandwidthHz = 600;     % 电流环目标带宽 [Hz]，C2000 参考值 800
cfg.Current.Kpd = 2*pi*cfg.Current.BandwidthHz*cfg.Ld;            % d 轴比例 [V/A]
cfg.Current.Kid = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % d 轴积分 [V/(A·s)]
cfg.Current.Kpq = 2*pi*cfg.Current.BandwidthHz*cfg.Lq;            % q 轴比例 [V/A]
cfg.Current.Kiq = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % q 轴积分 [V/(A·s)]
cfg.Current.VoltageLimit = voltage;    % 每轴限压 [V]
cfg.Current.MaxDutySpread = 0.75;  % 最大三相占空比跨度
if smo
cfg.StartA = 0.70;                 % 强拖 d 轴电流 [A]
cfg.IfDamp = 0.005;                % 强拖速度偏差到电角度修正 [rad/rpm]
cfg.IfFilter = 0.008;             % 反电势投影低通时间常数 [s]
cfg.IfPhaseMax = 0.32;            % 单侧阻尼角限幅 [rad]
cfg.StartAccel = 340;              % 强拖加速度上限 [rpm/s]
cfg.WeakA = 0.15;                   % 1050～1200 rpm 渐入负 Id 幅值 [A]
cfg.SmoGain = 11;                   % 滑模注入幅值 [V]
cfg.SmoBand = 1.02;                % 饱和边界层 [A]
cfg.SmoFilter = 1100;              % 反电势低通角频率 [rad/s]
cfg.SmoPLL = 255;                  % 锁相环自然角频率 [rad/s]
cfg.SmoTakeover = 155;             % 正转开环切换给定 [rpm]
end
cfg.AlignA = 0.70;                 % 实机定位电流 [A]
cfg.TripA = 1.0;                   % 定向、单机相电流保护 [A]
cfg.DynoTripA = 2.05;              % 对拖闭环 M1 每相保护 [A]
cfg.BrakeTripA = 1.35;             % 对拖闭环 M2 每相保护 [A]
cfg.BrakeMaxA = 1.0;               % 600 rpm 负载电流上限 [A]
cfg.BrakeSlew = 8;                 % 大负载加载、卸载斜率 [A/s]
cfg.FastTripA = 3.20;              % 仅 1200 rpm 对拖 M1 相电流保护 [A]
cfg.FastBrakeTripA = 2.40;         % 仅 1200 rpm 对拖 M2 相电流保护 [A]
cfg.FastBrakeA = 2;               % 高速制动电流上限 [A]
cfg.FastSlew = 4;                 % 高速制动电流斜率 [A/s]
cfg.MaxRpm = 1200;                   % 实机正转命令上限 [rpm]
cfg.TrialMs = 5500;                % 单次低速实机测试最长时间，含校准 [ms]
assert(cfg.CPR==10000 && cfg.PolePairs==3 && cfg.TripA<=1.0 && cfg.AlignA<=0.70 && cfg.MaxRpm<=1200 && cfg.TrialMs<=6000);
assert(cfg.BrakeMaxA>0 && cfg.BrakeMaxA<=1 && cfg.BrakeMaxA<cfg.BrakeTripA && cfg.BrakeTripA<=1.35);
assert(cfg.Speed.IqMax<cfg.FastTripA && cfg.DynoTripA<=2.05 && cfg.BrakeSlew>0 && cfg.BrakeSlew<=8);
assert(cfg.FastTripA<=3.2 && cfg.FastBrakeTripA<=2.4 && cfg.FastBrakeA<=2 && cfg.FastSlew>0 && cfg.FastSlew<=4);
assert(cfg.Current.MaxDutySpread<=0.75);
assert(cfg.Timing.Fast==50e-6 && cfg.Timing.Speed==1e-3);
if nargin==0,assignin('base','FOC',rmfield(cfg,'Port'));end
end
