function make_models(replace)
% 可选的源码重建。普通二次开发直接修改 SLX，用 build.ps1 生成新目标。
folder=fileparts(mfilename('fullpath'));
model='CM31_M1_XCP';
file=fullfile(folder,[model '.slx']);
assert(~bdIsLoaded(model) && (~isfile(file)||(nargin==1 && replace)),'先关闭并备份已编辑的 SLX。');
new_system(model);
set_param(model,'SystemTargetFile','ert.tlc','TargetLang','C', ...
   'SolverType','Fixed-step','Solver','FixedStepDiscrete','EnableMultiTasking','off', ...
   'ProdHWDeviceType','ARM Compatible->ARM Cortex-M','GenCodeOnly','on','StopTime','inf', ...
   'GenerateSampleERTMain','on','TargetOS','BareBoardExample', ...
   'ZeroInternalMemoryAtStartup','on','ZeroExternalMemoryAtStartup','on', ...
   'PostLoadFcn','addpath(fileparts(get_param(bdroot,''FileName''))); setup31(bdroot);', ...
   'InitFcn','cm31_mode(''sync'')');
set_param(model,'FixedStep','0.001','DefaultParameterBehavior','Tunable','ExtMode','on');
c=getActiveConfigSet(model);
set_param(c,'ExtModeTransport',3);
assert(coder.internal.xcp.isXCPOnSerialTarget(c));
set_param(c,'ExtModeAutomaticAllocSize','on');
supervisor(model);
loop=createSubsystem(model,'离线闭环',orange());
normal_loop(loop);
set_param(loop,'Position',[520 550 747 650],'ContentPreviewEnabled','on','Commented','on','FontSize','13');
button(model,807,15,'Normal  离线仿真','normal',orange());
button(model,1066,15,'External  外部模式','external',blue());
button(model,1325,15,'打开双环 FOC','foc',green());
finish(model);save_system(model,file);close_system(model,0);
end

function force31(p)
inputs(p,{'输入帧'});
op(p,'Demux','给定分解',{'输入帧'},'Outputs','[3 1 1 1 1 1 1]');
% u(6) 已经经过试验台限速，再由模型实现强拖加速度上限。
op(p,'Constant','每拍增量',{},'Value','single(FOC.StartAccel*FOC.Timing.Fast)');
op(p,'UnitDelay','上一拍转速',{},'InitialCondition','single(0)','SampleTime','0.00005');
op(p,'Sum','递增',{'上一拍转速','每拍增量'},'Inputs','++');
op(p,'MinMax','转速斜坡',{'给定分解/4','递增'},'Function','min','Inputs','2');
wire(p,'转速斜坡','上一拍转速');
op(p,'Gain','每步电角度',{'转速斜坡'},'Gain','single(2*pi*FOC.PolePairs*FOC.Timing.Fast/60)');
op(p,'UnitDelay','角度记忆',{},'InitialCondition','single(0)','SampleTime','0.00005');
op(p,'Sum','电角度积分',{'每步电角度','角度记忆'},'Inputs','++');
wire(p,'电角度积分','角度记忆');
op(p,'Sum','叠加定位角',{'给定分解/2','电角度积分'},'Inputs','++');
op(p,'Constant','接管转速',{},'Value','single(FOC.SmoTakeover)');
op(p,'RelationalOperator','达到切换速度',{'转速斜坡','接管转速'},'Operator','>=');
op(p,'DataTypeConversion','闭环标志',{'达到切换速度'},'OutDataTypeStr','single');
op(p,'Constant','强拖电流',{},'Value','single(FOC.StartA)');
op(p,'Switch','定位或强拖',{'强拖电流','给定分解/6','给定分解/5'},'Threshold','0.5');
op(p,'Terminator','隔离编码器',{'给定分解/3'});
op(p,'Mux','强拖帧',{'给定分解/1','叠加定位角','闭环标志','转速斜坡','定位或强拖','给定分解/6','给定分解/7'},'Inputs','7');
outputs(p,{'切换请求'},{'强拖帧'});
layout(p,'I-f 强拖启动  |  20 kHz','静止时反电势很小，先用 StartA 牵引转子。积分角经观测器内的反电势阻尼修正，达到 SmoTakeover 后改用估计角。');
end

function normal_loop(m)
folder=fileparts(mfilename('fullpath'));
add_block('built-in/Step',[m '/给定 rpm'],'Time','1','Before','600','After','600','SampleTime','0.00005','Position',[32 260 100 300]);
add_block('built-in/Step',[m '/负载 Nm'],'Time','2','Before','0','After','0.005','SampleTime','0.00005','Position',[32 355 100 395]);
add_block('built-in/UnitDelay',[m '/PWM 延迟'],'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','Position',[32 165 100 205]);
p=[m '/双机等效 PMSM'];
add_block('simulink/User-Defined Functions/MATLAB Function',p,'Position',[193 132 456 417],'BackgroundColor','[1 0.91 0.78]');
c=find(sfroot,'-isa','Stateflow.EMChart','Path',p);
c.Script=fileread(fullfile(folder,'bench_plant.m'));
a=find(c,'-isa','Stateflow.Data','Name','FOC');a.Scope='Parameter';
a=find(c,'-isa','Stateflow.Data','Name','x');a.Props.Array.Size='[9 1]';a.DataType='single';
add_block('built-in/Reshape',[m '/九路采样'],'OutputDimensionality','1-D array','Position',[550 165 605 205]);
ctrl=createSubsystem(m,'双环 FOC',green());
foc(ctrl);
set_param(ctrl,'Position',[710 130 942 240],'FontSize','13','FontWeight','bold');
for i=1:3
    src={'PWM 延迟','给定 rpm','负载 Nm'};
    add_line(m,[src{i} '/1'],sprintf('双机等效 PMSM/%d',i),'autorouting','on');
end
add_line(m,'双机等效 PMSM/1','九路采样/1','autorouting','on');
add_line(m,'九路采样/1','双环 FOC/1','autorouting','on');
add_block('built-in/Goto',[m '/发送'],'GotoTag','PWM','Position',[1080 138 1190 162],'ShowName','off');
add_block('built-in/From',[m '/读取'],'GotoTag','PWM','Position',[-138 173 -28 197],'ShowName','off');
add_line(m,'双环 FOC/1','发送/1','autorouting','on');add_line(m,'读取/1','PWM 延迟/1');
for k=1:5
    src={'双机等效 PMSM/2','双机等效 PMSM/3','双环 FOC/2','双环 FOC/3','双环 FOC/4'};
    name={'轴速 rpm','ia A','Id Iq A','Iq 给定 A','SMO rpm'};
    tags={'Rpm','Ia','IdIq','IqRef','Smo'};
    x=[724 724 1115 1115 1115];y=[280 375 280 375 475];
    add_block('built-in/Scope',[m '/' name{k}],'Position',[x(k) y(k)-18 x(k)+42 y(k)+18]);
    l=add_line(m,src{k},[name{k} '/1'],'autorouting','on');
    set_param(l,'Name',tags{k});set_param(get_param(l,'SrcPortHandle'),'DataLogging','on');
end
a=Simulink.Annotation(m,'CMFOC 3.1   |   Kinco 200 W 对拖等效对象   ·   Normal 离线仿真');a.FontSize=16;a.Position=[-120 10];
a=Simulink.Annotation(m,'强拖启动至 155 rpm，SMO 接管后升至 600 rpm，2 s 加载 0.005 N·m。绿色子系统同时用于固件生成。');a.FontSize=11;a.Position=[-120 69];
button(m,955,15,'切至外部模式','external',blue());
finish(m);
end

function button(m,x,y,label,action,color)
a=Simulink.Annotation(m,label);
a.ClickFcn=sprintf('cm31_mode(''%s'')',action);
a.FontSize=13;a.FontWeight='bold';a.ForegroundColor='[0.05 0.22 0.35]';
a.BackgroundColor=color;a.HorizontalAlignment='center';a.VerticalAlignment='middle';
a.FixedWidth='on';a.FixedHeight='on';a.Position=[x y x+222 y+32];
end

function supervisor(m)
note(m,30,10,'CMFOC 3.1   |   M1 SMO  ·  Kinco 200 W   |   XCP 实验台   ·   1 kHz',16);
note(m,30,60,'0 采集    1 仿真    2 短测    3 持续    4 M2 定向    5 对拖    |    实机需心跳',11);
src={'Mode','Speed rpm','Lease','Test word','Load A'};
dst={'ModeCmd','SpeedCmd','LeaseCmd','EchoCmd','LoadCmd'};
desc={'初始为 0，实机需从 0 重新使能','高速仅限对拖，常规 250～600 rpm','仅由试验脚本递增，停止刷新即撤销驱动','写入回读测试，独立于速度和控制','模式 5   |   1200 rpm 限 2 A，600 rpm 限 1 A'};
for k=1:5
    y=120+68*(k-1);
    op(m,'Constant',src{k},{},'Value',num2str(30*(k==2)),'OutDataTypeStr','single','SampleTime','0.001','Position',[72 y 165 y+36],'BackgroundColor',blue());
    op(m,'Outport',dst{k},src(k),'Position',[330 y+10 360 y+26]);
    note(m,415,y+5,desc{k},10);
end
note(m,30,480,'Board → XCP   |   1 kHz 分组上传。第 20 路为 SMO 估计转速，通道均为 single。',12);
op(m,'Inport','Board',{},'PortDimensions','26','SampleTime','0.001','OutDataTypeStr','single','Position',[50 600 80 620]);
add_block('simulink/Signal Attributes/Signal Conversion',[m '/Snapshot'],'ConversionOutput','Signal copy','Position',[177 590 235 630]);
wire(m,'Board','Snapshot');
op(m,'Outport','Monitor',{'Snapshot'},'Position',[410 602 440 618]);
ph=get_param([m '/Snapshot'],'PortHandles');set_param(ph.Outport,'Name','M1_FRAME','DataLogging','on');
dest=tagBlock(m,'DAQ',true,305,698);wire(m,'Snapshot',dest);
scopeNames={'机械速度 rpm','实测 ABZ','实测相电流 A','控制器 dq 电流 A','状态与保护','调度与链路','SMO 与轴速','负载电流 A','M2 轴速 rpm'};
idx={'[2 3 4]','[5 6]','[8 9]','[10 11 12]','[1 13 14 15]','[16 17 18 19]','[20 3]','[23 24 25]','[22]'};
legend={'指令 / ABZ 正向或虚拟轴速 / 原始轴速','原始四倍频计数 / Z 累计','ia / ib，来自板端 ADC','Id / Iq / Iq*','模式 / 状态 / 故障 / 桥臂位图','峰值 μs / 通信错误 / 步号 / 回显','SMO 估计 / ABZ 实测 rpm','M2 制动给定 / 实测 / Id','M2 原始方向，21 计数，26 校准状态'};
for i=1:numel(idx)
    y=121+(i-1)*86;
    source=tagBlock(m,'DAQ',false,829,y);
    name=['选择' num2str(i)];
    add_block('simulink/Signal Routing/Selector',[m '/' name],'NumberOfDimensions','1', ...
      'IndexMode','One-based','IndexOptionArray',{'Index vector (dialog)'}, ...
      'IndexParamArray',idx(i),'InputPortWidth','26','Position',[980 y-16 1018 y+16],'ShowName','off');
    wire(m,source,name);
    snap=['Channel' num2str(i)];
    add_block('simulink/Signal Attributes/Signal Conversion',[m '/' snap], ...
        'ConversionOutput','Signal copy','Position',[1055 y-14 1090 y+14],'ShowName','off');
    wire(m,name,snap);
    op(m,'Scope',scopeNames{i},{snap},'Position',[1135 y-20 1175 y+20]);
    note(m,1210,y-10,legend{i},10);
end
note(m,30,790,'通道 7 为实测母线电压 [V]。双击右侧 Scope 或打开 SDI 检查 M1_FRAME。',11);
note(m,30,830,'点击页首切换模式后运行。外部模式下离线闭环置灰，板端运行同一份双环 FOC。',11);
end

function foc(m)
note(m,25,8,'M1   |   SMO 无感双环 FOC    ·    ADC 20 kHz    ·    调速 1 kHz',16);
note(m,25,57,'向下查看强拖与 SMO。电角度 rad，电流 A，母线 V，转速 rpm。M1 反馈不使用编码器。',11);
tags={'Iabc','Vbus','Theta','Rpm','Target','IdRef','Closed','Run'};
op(m,'Inport','Signals',{},'SampleTime','0.00005','PortDimensions','9','OutDataTypeStr','single','Position',[42 285 72 305]);
wire(m,'Signals',tagBlock(m,'ADC',true,88,295));
set_param([m '/Signals'],'Position',[-55 285 -25 305]);
set_param([m '/发送 ADC'],'Position',[-15 284 65 306]);
src=tagBlock(m,'ADC',false,25,948);
r='强拖启动';
sub(m,r,{src},@force31);
set_param([m '/' r],'Position',[155 921 256 975]);

d=tagBlock(m,'Duty',false,25,1013);
op(m,'UnitDelay','电压延迟',{d},'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','Position',[163 994 220 1032]);
name='滑模观测器与锁相环';
p=[m '/' name];
add_block('simulink/User-Defined Functions/MATLAB Function',p,'Position',[300 918 540 1038],'BackgroundColor','lightBlue');
c=find(sfroot,'-isa','Stateflow.EMChart','Path',p);
c.Script=fileread(fullfile(fileparts(mfilename('fullpath')),'smo31.m'));
a=find(c,'-isa','Stateflow.Data','Name','FOC');a.Scope='Parameter';
add_line(m,[r '/1'],[name '/1'],'autorouting','on');
add_line(m,'电压延迟/1',[name '/2'],'autorouting','on');
op(m,'Reshape','控制采样',{name},'OutputDimensionality','1-D array','Position',[590 933 640 973]);
wire(m,'控制采样',tagBlock(m,'SMO',true,680,953));
op(m,'Outport','Estimate',{},'Position',[680 1003 710 1023]);
add_line(m,[name '/2'],'Estimate/1','autorouting','on');

note(m,25,880,'SMO  |  电流与上周期占空比 → 反电势 → PLL → 电角度、机械速度。低速以旋转磁场启动。',12);
op(m,'Demux','测量与给定',{tagBlock(m,'SMO',false,10,365)},'Outputs','[2 1 1 1 1 1 1 1]','Position',[132 115 138 475]);
ports=get_param([m '/测量与给定'],'PortHandles');
for i=1:8
 pos=get_param(ports.Outport(i),'Position');
 dest=tagBlock(m,tags{i},true,202,pos(2));wire(m,sprintf('测量与给定/%d',i),dest);
end
panel(m,'双相重构与 Clarke',382,110,{'Iabc'},{'Iab'},@reconstruct,blue());
panel(m,'Sin Cos',870,110,{'Theta'},{'Trig'},@sincosBlock,blue());
panel(m,'速度控制环路',382,307,{'Target','Rpm','Closed'},{'IqRef'},@speed31,green());
panel(m,'Park 变换',870,307,{'Iab','Trig'},{'IdIq'},@(p) rotation(p,false),green());
panel(m,'Controller 双轴电流调节',22,565,{'IdRef','IqRef','IdIq','Run'},{'Vdq'},@dq31,green());
panel(m,'逆 Park 变换',510,565,{'Vdq','Trig'},{'Vab'},@(p) rotation(p,true),green());
panel(m,'电压归一化与 SVPWM',998,565,{'Vab','Vbus'},{'Duty'},@pwm31,orange());
receivePorts(m,{'Duty','IdIq','IqRef'},{'DutyABC','CurrentDQ','IqRefA'},116,735);
set_param([m '/Estimate'],'Port','4');
note(m,510,759,'阅读顺序：采样 → Clarke → Park → 电流 PI → 逆 Park → SVPWM。',11);
note(m,510,808,'先看外环如何给出 Iq，再看内环如何让实测电流跟随。每 20 个电流周期更新一次速度环。',11);
end

function reconstruct(p)
inputs(p,{'ia ib'});
split(p,'两相','ia ib',2,1:2);
sumblk(p,'重构 ic','--',{'两相/1','两相/2'});
mux(p,'三相',{'两相/1','两相/2','重构 ic'});
sub(p,'Clarke',{'三相'},@clarke);
outputs(p,{'Iαβ'},{'Clarke'});
layout(p,'电流采集  |  低侧采样','三相星形绕组无中线，ia + ib + ic = 0。测得两相即可重建第三相，流入电机为正。');
end

function speed31(p)
inputs(p,{'给定 rpm','反馈 rpm','闭环许可'});
sumblk(p,'速度误差','+-',{'给定 rpm','反馈 rpm'});
rate(p,'误差降采样','速度误差','0.001');
rate(p,'许可降采样','闭环许可','0.001');
sub(p,'速度抗饱和 PI',{'误差降采样','许可降采样'},@(q) regulator(q,'speed'));
rate(p,'输出保持','速度抗饱和 PI','0.00005');
outputs(p,{'Iq 参考 A'},{'输出保持'});
layout(p,'速度外环  |  1 kHz','转速低于给定时，PI 增大 Iq 给定以补偿负载。Kp 决定即时响应，Ki 消除稳态偏差。');
end

function dq31(p)
inputs(p,{'Id 参考','Iq 参考','IdIq 反馈','运行'});
mux(p,'参考',{'Id 参考','Iq 参考'});
sub(p,'电流双 PI',{'参考','IdIq 反馈','运行'},@controllers);
outputs(p,{'UdUq'},{'电流双 PI'});
layout(p,'电流环  |  20 kHz','Id 调节磁链，Iq 产生转矩。两路 PI 把电流误差变为电压指令，限压时抑制积分累积。');
end

function pwm31(p)
inputs(p,{'Uαβ','Udc'});
constant(p,'最低分母','1');
extrema(p,'有效母线','max',{'Udc','最低分母'});
divide(p,'标度','Uαβ','有效母线');
sub(p,'逆 Clarke',{'标度'},@inverseclarke);
sub(p,'SVPWM',{'逆 Clarke'},@svpwm);
outputs(p,{'三相占空比'},{'SVPWM'});
layout(p,'调制  |  最大最小值法','母线归一化，三相居中，限制最大占空比差。桥臂使能由独立保护逻辑控制。');
end
function regulator(p,axis)
% 三个控制器各自生成独立原生块，改一个轴不会影响另一个轴。
inputs(p,{'误差','使能'});
speedLoop=strcmp(axis,'speed');
if speedLoop
    kp='FOC.Speed.Kp'; ki='FOC.Speed.Ki*FOC.Timing.Speed';
    lo='-FOC.Speed.IqMax'; hi='FOC.Speed.IqMax'; il='FOC.Speed.IntegralMin'; ih='FOC.Speed.IntegralMax';
    ff='FOC.Speed.IqFeedforward';
    description='速度 PI  |  输入 rpm，输出 Iq* [A]';
else
    kp=['FOC.Current.Kp' axis]; ki=['FOC.Current.Ki' axis '*FOC.Timing.Fast'];
    hi='FOC.Current.VoltageLimit'; lo=['-' hi]; il=lo; ih=hi; ff='0';
    description=[axis ' 轴电流 PI  |  输入 A，输出 V，积分步长为电流环周期'];
end
gain(p,'比例 Kp','误差',kp);
gain(p,'积分增量 KiTs','误差',ki);
delay(p,'积分记忆','0');
sumblk(p,'试算积分','++',{'积分增量 KiTs','积分记忆'});
sat(p,'积分限幅','试算积分',il,ih);
trial='试算积分';
if speedLoop, trial='积分限幅'; end
constant(p,'前馈',ff);
sumblk(p,'未限幅输出','+++',{'比例 Kp',trial,'前馈'});
sat(p,'输出限幅','未限幅输出',lo,hi);
sub(p,'条件积分判据',{'未限幅输出','误差'},@(q) antiwindup(q,lo,hi));
choose(p,'冻结积分','条件积分判据','积分限幅','积分记忆');
constant(p,'复位值','0');
choose(p,'状态复位','使能','冻结积分','复位值');
wire(p,'状态复位','积分记忆');
constant(p,'零输出','0');
choose(p,'输出使能','使能','输出限幅','零输出');
outputs(p,{'控制量'},{'输出使能'});
set_param([p '/积分记忆'],'Orientation','left');
place(p,{
    '误差',[45 142 75 158]
    '比例 Kp',[180 127 255 173]
    '积分增量 KiTs',[180 252 255 298]
    '试算积分',[348 260 386 320]
    '积分限幅',[474 270 514 310]
    '前馈',[445 204 496 234]
    '未限幅输出',[590 133 630 235]
    '输出限幅',[750 164 795 204]
    '条件积分判据',[670 310 835 410]
    '冻结积分',[908 322 952 510]
    '状态复位',[1170 385 1214 565]
    '复位值',[1075 520 1115 550]
    '使能',[884 127 914 143]
    '零输出',[1075 240 1115 272]
    '输出使能',[1170 166 1214 274]
    '控制量',[1310 212 1340 228]
    '积分记忆',[508 576 558 624]
    },{'使能',1,'Enable'});
note(p,25,8,description,15);
note(p,25,58,[kp '    |    ' ki '    |    退出控制时积分清零。'],11);
note(p,25,650,['输出范围    ' lo '  至  ' hi '      积分范围    ' il '  至  ' ih],11);
finish(p);
end


function antiwindup(p,lo,hi)
inputs(p,{'试算输出','误差'});
compare(p,'低于上限','试算输出','<',hi);
compare(p,'高于下限','试算输出','>',lo);
compare(p,'误差为负','误差','<','0');
compare(p,'误差为正','误差','>','0');
logic(p,'上限可恢复','OR',{'低于上限','误差为负'});
logic(p,'下限可恢复','OR',{'高于下限','误差为正'});
logic(p,'允许积分','AND',{'上限可恢复','下限可恢复'});
outputs(p,{'更新积分'},{'允许积分'});
place(p,{
    '试算输出',[35 152 65 168]
    '误差',[35 232 65 248]
    '低于上限 阈值',[305 180 377 210]
    '低于上限',[435 143 475 213]
    '误差为负 阈值',[305 260 377 290]
    '误差为负',[435 223 475 293]
    '高于下限 阈值',[305 400 377 430]
    '高于下限',[435 363 475 433]
    '误差为正 阈值',[305 480 377 510]
    '误差为正',[435 443 475 513]
    '上限可恢复',[600 138 655 298]
    '下限可恢复',[600 358 655 518]
    '允许积分',[780 270 835 386]
    '更新积分',[930 320 960 336]
    },{'试算输出',1,'Trial';'误差',1,'Error'});
note(p,25,5,'条件积分  |  抗饱和',15);
note(p,25,52,'输出触顶时只允许负误差继续积分，触底时只允许正误差继续积分。',11);
finish(p);
end


function clarke(p)
inputs(p,{'Iabc'});
split(p,'分相','Iabc',3,[1 2]);
gain(p,'两倍 ib','分相/2','2');
sumblk(p,'正交分量','++',{'分相/1','两倍 ib'});
gain(p,'幅值不变','正交分量','1/sqrt(3)');
mux(p,'静止坐标电流',{'分相/1','幅值不变'});
outputs(p,{'Iαβ A'},{'静止坐标电流'});
layout(p,'Clarke  |  三相静止坐标 → 两相静止坐标','iα = ia，iβ = (ia + 2 ib) / √3。使用幅值不变约定，α 轴与 A 相重合。');
end


function controllers(p)
inputs(p,{'IdIq 参考','IdIq 反馈','使能'});
sumblk(p,'电流偏差','+-',{'IdIq 参考','IdIq 反馈'});
split(p,'d 与 q','电流偏差',2,1:2);
sub(p,'Inner D axis Controller',{'d 与 q/1','使能'},@(q) regulator(q,'d'));
sub(p,'Inner Q axis Controller',{'d 与 q/2','使能'},@(q) regulator(q,'q'));
mux(p,'电压指令',{'Inner D axis Controller','Inner Q axis Controller'});
outputs(p,{'UdUq V'},{'电压指令'});
layout(p,'Controller  |  d 轴励磁与 q 轴转矩独立调节', ...
    'FOC.Current.Kpd、Kid 与 Kpq、Kiq 分轴整定。带宽初值可按 Kp = 2π f L，Ki = 2π f Rs 估算。');
end


function sincosBlock(p)
inputs(p,{'电角度 rad'});
op(p,'Trigonometry','正弦',{'电角度 rad'},'Operator','sin');
op(p,'Trigonometry','余弦',{'电角度 rad'},'Operator','cos');
mux(p,'三角函数对',{'正弦','余弦'});
outputs(p,{'sin cos'},{'三角函数对'});
layout(p,'电角度三角函数','电角度变化量 = 极对数 × 机械角变化量。Park 和逆 Park 共用同一组正弦与余弦。');
end


function rotation(p,inverse)
inputs(p,{'输入矢量','sin cos'});
split(p,'分量','输入矢量',2,1:2);
split(p,'正弦余弦','sin cos',2,1:2);
prodblk(p,'x cos',{'分量/1','正弦余弦/2'});
prodblk(p,'y sin',{'分量/2','正弦余弦/1'});
prodblk(p,'y cos',{'分量/2','正弦余弦/2'});
prodblk(p,'x sin',{'分量/1','正弦余弦/1'});
if inverse
    first='+-'; second='++'; formula='逆 Park  |  Uα = Ud cos θ − Uq sin θ，Uβ = Uq cos θ + Ud sin θ';
else
    first='++'; second='+-'; formula='Park  |  Id = Iα cos θ + Iβ sin θ，Iq = Iβ cos θ − Iα sin θ';
end
sumblk(p,'第一分量',first,{'x cos','y sin'});
sumblk(p,'第二分量',second,{'y cos','x sin'});
mux(p,'输出矢量',{'第一分量','第二分量'});
outputs(p,{'变换结果'},{'输出矢量'});
place(p,{
    '输入矢量',[40 202 70 218]
    'sin cos',[40 462 70 478]
    '分量',[155 130 160 290]
    '正弦余弦',[155 390 160 550]
    'x cos',[512 122 555 210]
    'y sin',[512 252 555 340]
    'y cos',[512 382 555 470]
    'x sin',[512 512 555 600]
    '第一分量',[700 173 750 289]
    '第二分量',[700 433 750 549]
    '输出矢量',[888 101 894 621]
    '变换结果',[966 353 996 369]
    },{'分量',1,'x';'分量',2,'y';'正弦余弦',1,'sinTheta';'正弦余弦',2,'cosTheta'});
note(p,25,5,formula,15);
note(p,25,52,'x 和 y 为输入矢量的第一、第二分量。θ 为电角度 [rad]。d 轴沿转子磁链，正 q 轴产生正转矩。',11);
finish(p);
end


function inverseclarke(p)
inputs(p,{'αβ'});
split(p,'分量','αβ',2,1:2);
gain(p,'实轴投影','分量/1','-0.5');
gain(p,'虚轴投影','分量/2','sqrt(3)/2');
sumblk(p,'B 相','++',{'实轴投影','虚轴投影'});
sumblk(p,'C 相','+-',{'实轴投影','虚轴投影'});
mux(p,'三相',{'分量/1','B 相','C 相'});
outputs(p,{'abc'},{'三相'});
layout(p,'逆 Clarke  |  αβ → abc','A 相取 α，B 和 C 相由 −α/2 与 ±√3 β/2 叠加。');
end


function svpwm(p)
inputs(p,{'三相指令'});
extrema(p,'最大值','max',{'三相指令'});
extrema(p,'最小值','min',{'三相指令'});
sumblk(p,'极值之和','++',{'最大值','最小值'});
gain(p,'公共分量','极值之和','0.5');
sumblk(p,'居中调制','+-',{'三相指令','公共分量'});
sumblk(p,'占空比跨度','+-',{'最大值','最小值'});
constant(p,'最大跨度','FOC.Current.MaxDutySpread');
extrema(p,'跨度下限','max',{'占空比跨度','最大跨度'});
divide(p,'缩放系数','最大跨度','跨度下限');
prodblk(p,'线性限幅',{'居中调制','缩放系数'});
constant(p,'中心值','0.5');
sumblk(p,'占空比','++',{'中心值','线性限幅'});
outputs(p,{'Duty ABC'},{'占空比'});
place(p,{
    '三相指令',[45 113 75 129]
    '最大值',[315 142 365 186]
    '最小值',[315 298 365 342]
    '极值之和',[681 210 721 290]
    '公共分量',[792 230 856 270]
    '居中调制',[954 141 1002 285]
    '占空比跨度',[606 407 646 513]
    '最大跨度',[251 584 325 618]
    '跨度下限',[831 429 879 551]
    '缩放系数',[1090 364 1138 532]
    '线性限幅',[1210 138 1258 438]
    '中心值',[1285 101 1325 135]
    '占空比',[1390 80 1438 312]
    'Duty ABC',[1550 188 1580 204]
    },{'三相指令',1,'DutyRaw';'最大值',1,'Dmax';'最小值',1,'Dmin';'最大跨度',1,'Limit'});
note(p,25,5,'SVPWM  |  最大最小值法零序注入',15);
note(p,25,52,'三相同减 (max + min)/2 不改变线电压。跨度超限时等比例缩小，保留电压矢量方向。',11);
finish(p);
end


function inputs(p,names)
for i=1:numel(names)
    op(p,'Inport',names{i},{},'Port',num2str(i));
end
end


function outputs(p,names,sources)
for i=1:numel(names)
    op(p,'Outport',names{i},sources(i),'Port',num2str(i));
end
end


function sub(p,name,sources,builder)
child=createSubsystem(p,name,green());
builder(child);
for i=1:numel(sources), wire(p,sources{i},[name '/' num2str(i)]); end
end


function child=createSubsystem(p,name,color)
child=[p '/' name];
add_block('built-in/Subsystem',child,'BackgroundColor',color,'Position',[150 60 340 150]);
set_param(child,'ContentPreviewEnabled','off');
end


function panel(p,name,x,y,ins,outs,builder,color)
child=createSubsystem(p,name,color);
builder(child);
height=max([3 numel(ins) numel(outs)])*34;
set_param(child,'Position',[x+125 y x+305 y+height],'FontSize','12','FontWeight','bold');
ports=get_param(child,'PortHandles');
assert(numel(ports.Inport)==numel(ins) && numel(ports.Outport)==numel(outs),name);
for k=1:numel(ins)
    pos=get_param(ports.Inport(k),'Position');
    source=tagBlock(p,ins{k},false,x,pos(2));
    wire(p,source,[name '/' num2str(k)]);
end
for k=1:numel(outs)
    pos=get_param(ports.Outport(k),'Position');
    dest=tagBlock(p,outs{k},true,x+326,pos(2));
    wire(p,[name '/' num2str(k)],dest);
end
end


function name=tagBlock(p,tag,send,x,y)
if send
    type='Goto'; name=['发送 ' tag];
else
    type='From'; name=['读取 ' tag];
end
b=add_block(['built-in/' type],[p '/' name],'MakeNameUnique','on','GotoTag',tag, ...
    'ShowName','off','Position',[x y-11 x+104 y+11]);
name=get_param(b,'Name');
end


function receivePorts(p,tags,names,x,y)
for i=1:numel(tags)
    left=x+335*floor((i-1)/3);
    row=y+54*mod(i-1,3);
    source=tagBlock(p,tags{i},false,left,row);
    op(p,'Outport',names{i},{source},'Port',num2str(i),'Position',[left+180 row-8 left+210 row+8]);
end
end


function op(p,type,name,src,varargin)
if strcmp(type,'Trigonometry')
    lib='simulink/Math Operations/Trigonometric Function';
elseif strcmp(type,'RateTransition')
    lib='simulink/Signal Attributes/Rate Transition';
else
    lib=['built-in/' type];
end
add_block(lib,[p '/' name],varargin{:});
for i=1:numel(src), wire(p,src{i},[name '/' num2str(i)]); end
end


function wire(p,source,dest)
if ~contains(source,'/'), source=[source '/1']; end
if ~contains(dest,'/'), dest=[dest '/1']; end
add_line(p,source,dest,'autorouting','on');
end


function rate(p,name,source,ts)
op(p,'RateTransition',name,{source},'OutPortSampleTime',ts);
end


function delay(p,name,ic)
op(p,'UnitDelay',name,{},'InitialCondition',ic,'SampleTime','-1');
end


function gain(p,name,src,value)
op(p,'Gain',name,{src},'Gain',['single(' value ')'],'Multiplication','Element-wise(K.*u)');
end


function constant(p,name,value)
op(p,'Constant',name,{},'Value',['single(' value ')'],'OutDataTypeStr','single','SampleTime','inf');
end


function sumblk(p,name,signs,src)
op(p,'Sum',name,src,'Inputs',signs,'IconShape','rectangular');
end


function prodblk(p,name,src)
op(p,'Product',name,src,'Inputs','**');
end


function divide(p,name,num,den)
op(p,'Product',name,{num,den},'Inputs','*/');
end


function compare(p,name,src,relation,threshold)
constant(p,[name ' 阈值'],threshold);
op(p,'RelationalOperator',name,{src,[name ' 阈值']},'Operator',relation);
end


function logic(p,name,operation,src)
op(p,'Logic',name,src,'Operator',operation,'Inputs',num2str(numel(src)));
end


function choose(p,name,test,yes,no)
op(p,'Switch',name,{yes,test,no},'Criteria','u2 ~= 0');
end


function sat(p,name,src,lo,hi)
op(p,'Saturate',name,{src},'UpperLimit',['single(' hi ')'],'LowerLimit',['single(' lo ')']);
end


function extrema(p,name,fn,src)
op(p,'MinMax',name,src,'Function',fn,'Inputs',num2str(numel(src)));
end


function mux(p,name,src)
op(p,'Mux',name,src,'Inputs',num2str(numel(src)),'ShowName','off');
end


function split(p,name,src,n,used)
op(p,'Demux',name,{src},'Outputs',num2str(n),'ShowName','off');
for k=setdiff(1:n,used)
    op(p,'Terminator',sprintf('%s 保留%d',name,k),{[name '/' num2str(k)]},'ShowName','off');
end
end


function place(p,table,links)
% 在重排前保留端口连接，然后按信号流顺序重新正交布线。
pairs=zeros(0,2);
for k=1:size(table,1)
    ph=get_param([p '/' table{k,1}],'PortHandles');
    for dst=ph.Inport(:)'
        src=get_param(get_param(dst,'Line'),'SrcPortHandle');
        pairs(end+1,:)=[src dst]; %#ok<AGROW>
    end
end
for k=1:size(pairs,1), delete_line(p,pairs(k,1),pairs(k,2)); end
for k=1:size(table,1), set_param([p '/' table{k,1}],'Position',table{k,2}); end
if nargin>=3
    for i=1:size(links,1)
        ph=get_param([p '/' links{i,1}],'PortHandles');
        src=ph.Outport(links{i,2});
        xy=get_param(src,'Position');
        dest=tagBlock(p,links{i,3},true,xy(1)+24,xy(2));
        wire(p,sprintf('%s/%d',links{i,1},links{i,2}),dest);
        ids=find(pairs(:,1)==src);
        assert(~isempty(ids));
        for k=ids(:)'
            xy=get_param(pairs(k,2),'Position');
            from=tagBlock(p,links{i,3},false,xy(1)-128,xy(2));
            ph=get_param([p '/' from],'PortHandles');
            pairs(k,1)=ph.Outport;
        end
    end
end
for k=1:size(pairs,1), add_line(p,pairs(k,1),pairs(k,2),'autorouting','on'); end
end


function layout(p,title,detail)
Simulink.BlockDiagram.arrangeSystem(p,'FullLayout','true');
b=find_system(p,'SearchDepth',1,'Type','Block');
positions=cell2mat(get_param(b,'Position'));
x=min(positions(:,1)); y=min(positions(:,2));
note(p,x,y-108,title,14);
note(p,x,y-69,detail,11);
finish(p);
end


function note(p,x,y,desc,fontSize)
a=Simulink.Annotation(p,desc);
a.FontSize=fontSize;
a.ForegroundColor='[0.09 0.23 0.36]';
a.Position=[x y x+max(450,round(fontSize*1.32*strlength(desc))) y+33];
end


function finish(p)
set_param(p,'ZoomFactor','FitSystem');
end


function c=blue()
c='[0.82 0.91 0.98]';
end

function c=green()
c='[0.81 0.93 0.86]';
end

function c=orange()
c='[1 0.89 0.76]';
end
