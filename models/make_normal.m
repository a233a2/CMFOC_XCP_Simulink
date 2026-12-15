function make_normal(replace)
% 只在重新搭建离线对象时执行。控制器引用实际部署的 FOC 模型。
folder=fileparts(mfilename('fullpath'));
m='CM31_M1_Normal';
file=fullfile(folder,[m '.slx']);
assert(~bdIsLoaded(m) && (~isfile(file)||(nargin==1&&replace)),'请先备份和关闭离线模型。');
load_system(fullfile(folder,'CM31_M1_FOC.slx'));
new_system(m);
set_param(m,'SolverType','Fixed-step','Solver','FixedStepDiscrete','EnableMultiTasking','off', ...
    'FixedStep','0.00005','StopTime','3','SignalLogging','on','ReturnWorkspaceOutputs','on', ...
    'ProdHWDeviceType','ARM Compatible->ARM Cortex-M','HardwareBoard','CMFOC31', ...
    'PostLoadFcn','addpath(fileparts(get_param(bdroot,''FileName''))); setup31(bdroot);');
add_block('built-in/Step',[m '/给定 rpm'],'Time','1','Before','30','After','60','SampleTime','0.00005','Position',[32 255 100 295]);
add_block('built-in/Step',[m '/负载 Nm'],'Time','2','Before','0','After','0.005','SampleTime','0.00005','Position',[32 350 100 390]);
add_block('built-in/UnitDelay',[m '/PWM 延迟'],'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','Position',[32 160 100 200]);
p=[m '/双机等效 PMSM'];
add_block('simulink/User-Defined Functions/MATLAB Function',p,'Position',[193 132 456 417],'BackgroundColor','[1 0.91 0.78]');
c=find(sfroot,'-isa','Stateflow.EMChart','Path',p);
c.Script=fileread(fullfile(folder,'bench_plant.m'));
a=find(c,'-isa','Stateflow.Data','Name','FOC');a.Scope='Parameter';
a=find(c,'-isa','Stateflow.Data','Name','x');a.Props.Array.Size='[9 1]';a.DataType='single';
add_block('built-in/Reshape',[m '/九路采样'],'OutputDimensionality','1-D array','Position',[550 157 605 202]);
add_block('built-in/ModelReference',[m '/CM31 控制器'],'ModelName','CM31_M1_FOC','SimulationMode','Normal','Position',[710 125 942 235],'BackgroundColor','[0.8 0.94 0.86]');
for i=1:3
    src={'PWM 延迟','给定 rpm','负载 Nm'};
    add_line(m,[src{i} '/1'],sprintf('双机等效 PMSM/%d',i),'autorouting','on');
end
add_line(m,'双机等效 PMSM/1','九路采样/1','autorouting','on');
add_line(m,'九路采样/1','CM31 控制器/1','autorouting','on');
add_block('built-in/Goto',[m '/发送'],'GotoTag','PWM','Position',[1080 133 1190 157],'ShowName','off');
add_block('built-in/From',[m '/读取'],'GotoTag','PWM','Position',[-138 168 -28 192],'ShowName','off');
add_line(m,'CM31 控制器/1','发送/1','autorouting','on');add_line(m,'读取/1','PWM 延迟/1');
for k=1:4
    src={'双机等效 PMSM/2','双机等效 PMSM/3','CM31 控制器/2','CM31 控制器/3'};
    name={'轴速 rpm','ia A','Id Iq A','Iq 给定 A'};
    tags={'Rpm','Ia','IdIq','IqRef'};
    x=[724 724 1115 1115];y=[275 370 268 365];
    add_block('built-in/Scope',[m '/' name{k}],'Position',[x(k) y(k)-18 x(k)+42 y(k)+18]);
    l=add_line(m,src{k},[name{k} '/1'],'autorouting','on');
    set_param(l,'Name',tags{k});set_param(get_param(l,'SrcPortHandle'),'DataLogging','on');
end
a=Simulink.Annotation(m,'CMFOC 3.1   |   Kinco 200 W 对拖等效对象   ·   Normal 离线仿真');a.FontSize=16;a.Position=[-120 10];
a=Simulink.Annotation(m,'初始 30 rpm，1 s 切换到 60 rpm，2 s 加载 0.005 N·m。双击绿色引用模型修改控制器，真实轴角仅用于离线反馈。');a.FontSize=11;a.Position=[-120 69];
set_param(m,'ZoomFactor','FitSystem');save_system(m,file);close_system(m,0);close_system('CM31_M1_FOC',0);
end
