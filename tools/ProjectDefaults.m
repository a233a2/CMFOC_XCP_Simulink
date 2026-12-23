%% CMFOC 3.1 独立模型，修改后保存。仿真与编译均自动读取本文件。
cfg.Port = 'COM10';       % CH343 串口号，按设备管理器修改
OpenOcdRoot = '';                   % 留空自动查找，也可填 'D:\Tools\openocd'（含 bin 的根目录，支持相对本文件的路径）
cfg.Baud = 6000000;       % XCP 串口波特率
cfg.Axis = 1;             % 快环触发与采样轴，1 为 M1，2 为 M2
cfg.PwmHz = 20000;        % PWM 定时器载波频率 [Hz]，10000 或 20000
cfg.FastHz = 10000;       % ADC 中断算法频率 [Hz]，10000 或 20000，不高于载波
cfg.DeadtimeNs = 500;     % 定时器死区 [ns]，100～1500，诊断版输出禁用
cfg.Reference = 2;        % 在线参考值
cfg.Gain = 3;             % 在线比例增益
cfg.Bias = 1;             % 在线偏置
cfg.Limit = 10;           % 在线对称限幅

%% 快环具名参数。用 Tune_ 前缀，在 Fast 的 Gain 等模块中直接填写变量名。
Tune_Trim = CMFOC_Param(1,0,2);   % 输出微调 [倍]，默认 1，允许 0～2
