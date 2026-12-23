%% CMFOC 3.1  |  SMO  |  修改后保存，运行本脚本或直接打开同目录 SLX
% 仅配置参数。不会连接串口、烧录或启动电机。
% 只有串口号和速度 Kp、Ki 可免重烧。两套例程共用板端波特率。
cm31Folder = fileparts(mfilename('fullpath'));
addpath(fileparts(fileparts(cm31Folder)),'-begin');
cfg = struct();
cfg.Port = CMFOC_Port();           % 本例程可直接改成 'COM7'，默认沿用安装设置
OpenOcdRoot = '';                   % 留空自动查找，也可填 'D:\Tools\openocd'（含 bin 的根目录，支持相对本文件的路径）
cfg.Baud = 6000000;                % CH343 波特率，APB1 为 48 MHz，主机与固件必须一致
assert(ismember(cfg.Baud,[2000000 3000000 4000000 6000000]));

%% Kinco 200 W 对拖台  |  电机与编码器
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

%% 速度环  |  Kp、Ki 可在停机时通过模型按钮应用
cfg.Speed.Kp = 0.007;              % 比例 [A/rpm]
cfg.Speed.Ki = 0.22;              % 积分 [A/(rpm·s)]
cfg.Speed.IqFeedforward = 0;       % 摩擦前馈 [A]
cfg.Speed.IqMax = 2.90;            % 速度环电流上限 [A]
cfg.Speed.IntegralMin = -0.65;     % 积分下限 [A]
cfg.Speed.IntegralMax = 2.85;      % 积分上限 [A]

%% 电流环  |  20 kHz
cfg.Current.BandwidthHz = 600;     % 电流环目标带宽 [Hz]，C2000 参考值 800
cfg.Current.Kpd = 2*pi*cfg.Current.BandwidthHz*cfg.Ld;            % d 轴比例 [V/A]
cfg.Current.Kid = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % d 轴积分 [V/(A·s)]
cfg.Current.Kpq = 2*pi*cfg.Current.BandwidthHz*cfg.Lq;            % q 轴比例 [V/A]
cfg.Current.Kiq = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % q 轴积分 [V/(A·s)]
cfg.Current.VoltageLimit = 10.9;    % 每轴限压 [V]
cfg.Current.MaxDutySpread = 0.75;  % 最大三相占空比跨度

%% I-f 强拖及滑模观测器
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

%% 定位与保护  |  修改后需重建并烧录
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
assert(ischar(cfg.Port) && ~isempty(regexp(cfg.Port,'^COM[1-9][0-9]*$','once')),'串口格式示例 COM7');
if ~exist('cm31ReadOnly','var')
    CMFOC_Load(cm31Folder,cfg);
end
