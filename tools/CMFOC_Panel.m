function CMFOC_Panel(m,op,wire,note,tagBlock,blue,green)
load_system('CMFOC31_lib');
note(m,30,10,'CMFOC 3.1   |   M1  ·  Kinco 200 W   |   XCP 实验台   ·   1 kHz',16);
note(m,30,60,'0 采集    1 仿真    2 短测    3 持续    4 M2 定向    5 对拖    |    实机需心跳',11);
src={'Mode','Speed rpm','Lease','Test word','Load A'};
dst={'ModeCmd','SpeedCmd','LeaseCmd','EchoCmd','LoadCmd'};
desc={'初始为 0，实机需从 0 重新使能','高速仅限对拖，常规 1～600 rpm','仅由试验脚本递增，停止刷新即撤销驱动','写入回读测试，独立于速度和控制','模式 5   |   1200 rpm 限 2 A，600 rpm 限 1 A'};
for k=1:5
    y=120+68*(k-1);
    op(m,'Constant',src{k},{},'Value',num2str(30*(k==2)),'OutDataTypeStr','single','SampleTime','0.001','Position',[72 y 165 y+36],'BackgroundColor',blue());
    op(m,'Outport',dst{k},src(k),'Position',[330 y+10 360 y+26]);
    note(m,415,y+5,desc{k},10);
end
op(m,'Constant','LED2',{},'Value','0','OutDataTypeStr','single','SampleTime','0.001','Position',[72 469 165 501],'BackgroundColor',blue());
add_block('CMFOC31_lib/Board LED',[m '/PC13'],'Position',[213 462 349 508],'ShowName','off');
wire(m,'LED2','PC13');
op(m,'Outport','LedState',{'PC13'},'Position',[393 477 423 493]);
note(m,463,475,'LED2   |   1 点亮，0 熄灭，独立于驱动',10);
note(m,30,542,'Board → XCP   |   1 kHz 分组上传。真实采样与虚拟电机分列，通道均为 single。',12);
op(m,'Inport','Board',{},'PortDimensions','29','SampleTime','0.001','OutDataTypeStr','single','Position',[50 600 80 620]);
add_block('simulink/Signal Attributes/Signal Conversion',[m '/Snapshot'],'ConversionOutput','Signal copy','Position',[177 590 235 630]);
wire(m,'Board','Snapshot');
op(m,'Outport','Monitor',{'Snapshot'},'Position',[410 602 440 618]);
ph=get_param([m '/Snapshot'],'PortHandles');set_param(ph.Outport,'Name','M1_FRAME','DataLogging','on');
dest=tagBlock(m,'DAQ',true,305,655);wire(m,'Snapshot',dest);
scopeNames={'机械速度 rpm','实测 ABZ','实测相电流 A','控制器 dq 电流 A','状态与保护','调度与链路','算法诊断','负载电流 A','M2 轴速 rpm','算法与增益'};
idx={'[2 3 4]','[5 6]','[8 9]','[10 11 12]','[1 13 14 15]','[16 17 18 19]','[20 8]','[23 24 25]','[22]','[27 28 29]'};
legend={'指令 / 控制反馈 / 实测轴速','原始四倍频计数 / Z 累计','ia / ib，来自板端 ADC','Id / Iq / Iq*','模式 / 状态 / 故障 / 桥臂位图','峰值 μs / 通信错误 / 步号 / 回显','20 为虚拟 ia 或 SMO 估速，8 为实测 ia','M2 制动给定 / 实测 / Id','M2 原始方向，21 计数，26 校准状态','算法 1 ABZ / 2 SMO，Kp / Ki'};
for i=1:numel(idx)
    y=121+(i-1)*86;
    source=tagBlock(m,'DAQ',false,829,y);
    name=['选择' num2str(i)];
    add_block('simulink/Signal Routing/Selector',[m '/' name],'NumberOfDimensions','1', ...
      'IndexMode','One-based','IndexOptionArray',{'Index vector (dialog)'}, ...
      'IndexParamArray',idx(i),'InputPortWidth','29','Position',[980 y-16 1018 y+16],'ShowName','off');
    wire(m,source,name);
    snap=['Channel' num2str(i)];
    add_block('simulink/Signal Attributes/Signal Conversion',[m '/' snap], ...
        'ConversionOutput','Signal copy','Position',[1055 y-14 1090 y+14],'ShowName','off');
    wire(m,name,snap);
    op(m,'Scope',scopeNames{i},{snap},'Position',[1135 y-20 1175 y+20]);
    note(m,1210,y-10,legend{i},10);
end
op(m,'Constant','Profile',{},'Value','[0 0 0]','OutDataTypeStr','single','SampleTime','0.001','Position',[72 693 165 729],'BackgroundColor',blue());
op(m,'Outport','ProfileCmd',{'Profile'},'Position',[330 703 360 719]);
a=Simulink.Annotation(m,'连接运行后点击此处应用 PreRUN 速度 PI');
a.Position=[430 698];a.FontSize=12;a.BackgroundColor=green();a.ClickFcn='CMFOC_Apply';
note(m,30,755,'保持 Mode、Lease、Load A 均为零。先确认右下角算法与增益回读，再启动。',11);
note(m,30,790,'通道 7 为实测母线电压 [V]。双击右侧 Scope 或打开 SDI 检查 M1_FRAME。',11);
a=Simulink.Annotation(m,'打开 CMFOC 3.1 信号库');
a.Position=[30 880];a.FontSize=12;a.ClickFcn='open_system(''CMFOC31_lib'')';
note(m,30,830,'点击页首切换模式后运行。外部模式下离线闭环置灰，板端运行同一份双环 FOC。',11);
note(m,30,950,'AS5600   |   0 关闭    1 M1 / J5    2 M2 / J6    ·    仅采集模式读硬件',12);
op(m,'Constant','AS Port',{},'Value','0','OutDataTypeStr','uint8','SampleTime','0.001','Position',[72 1001 165 1033],'BackgroundColor',blue());
op(m,'Constant','AS Sim',{},'Value','[1024 32]','OutDataTypeStr','single','SampleTime','0.001','Position',[72 1065 165 1097]);
add_block('CMFOC31_lib/Board AS5600',[m '/AS5600'],'Position',[255 985 445 1113]);
wire(m,'AS Port','AS5600/1');wire(m,'AS Sim','AS5600/2');
op(m,'Outport','ASMonitor',{'AS5600'},'Position',[625 1041 655 1057]);
ph=get_param([m '/AS5600'],'PortHandles');set_param(ph.Outport,'Name','AS_FRAME','DataLogging','on');
note(m,760,1010,'AS_FRAME    |    1 原始计数    2 机械角 [度]    3 有效位    4 状态',11);
note(m,760,1055,'仅有效位为 1 时使用角度。双击 AS5600 设置零位与方向。',10);
note(m,760,1090,'Normal 的 AS Sim 输入为 [原始计数 状态]，示例 1024 对应 90 度。',10);
end
