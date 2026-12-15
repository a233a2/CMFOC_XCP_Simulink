function cfg=PreRUN()
% CMFOC3.1 | 单路 M1，Kinco 200W 对拖台。修改硬件或 PI 参数后重新生成并烧录。
cfg.Port = 'COM10';                % CH343 串口，可直接修改，无需重新烧录
cfg.Baud = 2000000;                % 串口波特率，50 MHz APB1 整除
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
cfg.Speed.Kp = 0.014;              % 比例 [A/rpm]
cfg.Speed.Ki = 0.36;              % 积分 [A/(rpm·s)]
cfg.Speed.IqFeedforward = 0;       % 摩擦前馈 [A]
cfg.Speed.IqMax = 0.72;            % 速度环电流上限 [A]
cfg.Speed.IntegralMin = -0.65;     % 积分下限 [A]
cfg.Speed.IntegralMax = 0.65;      % 积分上限 [A]
cfg.Current.BandwidthHz = 600;     % 电流环目标带宽 [Hz]，C2000 参考值 800
cfg.Current.Kpd = 2*pi*cfg.Current.BandwidthHz*cfg.Ld;            % d 轴比例 [V/A]
cfg.Current.Kid = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % d 轴积分 [V/(A·s)]
cfg.Current.Kpq = 2*pi*cfg.Current.BandwidthHz*cfg.Lq;            % q 轴比例 [V/A]
cfg.Current.Kiq = 2*pi*cfg.Current.BandwidthHz*cfg.Rs;            % q 轴积分 [V/(A·s)]
cfg.Current.VoltageLimit = 6.5;    % 每轴限压 [V]
cfg.Current.MaxDutySpread = 0.54;  % 最大三相占空比跨度
cfg.AlignA = 0.70;                 % 实机定位电流 [A]
cfg.TripA = 1.0;                   % 每相软件保护 [A]，与电源输入电流不同
cfg.MaxRpm = 600;                   % 实机正转命令上限 [rpm]
cfg.TrialMs = 5500;                % 单次低速实机测试最长时间，含校准 [ms]
assert(cfg.CPR==10000 && cfg.PolePairs==3 && cfg.TripA<=1.0 && cfg.AlignA<=0.70 && cfg.MaxRpm<=600 && cfg.TrialMs<=6000);
assert(cfg.Timing.Fast==50e-6 && cfg.Timing.Speed==1e-3);
assignin('base','FOC',rmfield(cfg,'Port'));
end
