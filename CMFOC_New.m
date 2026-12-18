function m=CMFOC_New(file,kind)
% 创建独立的双速率 SLX 和参数脚本。不会连接目标，不覆盖已有文件。
if nargin<2,kind='basic';end
kind=validatestring(kind,{'basic','foc','deng','dual'});
dual=strcmp(kind,'dual');deng=strcmp(kind,'deng');foc=dual||deng||strcmp(kind,'foc');
if nargin==0||isempty(file)
    [f,d]=uiputfile('*.slx','在独立目录新建 CMFOC 模型','MyControl.slx');
    if isequal(f,0),m='';return,end
    file=fullfile(d,f);
end
[d,m,ext]=fileparts(char(file));
assert(isvarname(m)&&numel(m)<=32&&isempty(which(m))&&~bdIsLoaded(m)&& ...
    ~startsWith(upper(m),'CM31')&&~startsWith(upper(m),'CMFOC')&&~strcmpi(m,'PreRUN')&& ...
    any(strcmpi(ext,{'','.slx'})),'请使用未占用的 MATLAB 名称，最长 32 字符，避开 CM31、CMFOC 和 PreRUN。');
if isempty(d),d=pwd;end
if ~isfolder(d),mkdir(d);end
[ok,info]=fileattrib(d);assert(ok);d=info.Name;
file=fullfile(d,[m '.slx']);script=fullfile(d,'PreRUN.m');
assert(~isfile(file)&&~isfile(script)&&~isfolder(fullfile(d,'.cm31')),'请新建独立目录，不能覆盖已有项目。');
root=fileparts(mfilename('fullpath'));
CMFOC_Toolstrip;setpref('CMFOC31','root',root);
addpath(fullfile(root,'tools'));
if foc && bdIsLoaded('CM31_M1_XCP')
    src='CM31_M1_XCP';
    assert(strcmpi(get_param(src,'FileName'),fullfile(root,'Examples','ABZ',[src '.slx'])) && ...
        strcmp(get_param(src,'Dirty'),'off') && strcmp(get_param(src,'SimulationStatus'),'stopped') && ...
        strcmp(get_param(src,'ExtModeConnected'),'off'),'请先关闭其他例程，或保存并断开 ABZ 模型。');
end
if dual
    copyfile(fullfile(root,'tools','DualDefaults.m'),script);
elseif deng
    copyfile(fullfile(root,'tools','DengDefaults.m'),script);
elseif foc
    copyfile(fullfile(root,'tools','FocDefaults.m'),script);
else
    copyfile(fullfile(root,'tools','ProjectDefaults.m'),script);
end
cfg=CMFOC_Project('config',d);
cfg.Port=CMFOC_Port;
writelines(strrep(strtrim(fileread(script)),'''COM10''',['''' cfg.Port '''']),script);
new_system(m);
set_param(m,'SystemTargetFile','ert.tlc','TargetLang','C','GenCodeOnly','on',...
    'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','0.00005',...
    'EnableMultiTasking','off','ProdHWDeviceType','ARM Compatible->ARM Cortex-M',...
    'TargetOS','BareBoardExample','StopTime','1','GenerateSampleERTMain','on',...
    'DefaultParameterBehavior','Tunable','ExtMode','on','SaveOutput','off',...
    'Tag','CMFOC31Project','PreLoadFcn','if exist(''CMFOC_Project'',''file'')~=2, addpath(getpref(''CMFOC31'',''root'')); end', ...
    'PostLoadFcn','CMFOC_Project(''load'',bdroot);','InitFcn','CMFOC_Project(''sync'',bdroot);');
set_param(getActiveConfigSet(m),'ExtModeTransport',3);
set_param(m,'ExtModeArmWhenConnect','on','ExtModeLogAll','on','ExtModeTrigMode','normal',...
    'ExtModeSendContiguousSamples','off','SimulationMode','normal');
load_system('CMFOC31_lib');
if dual
    cm31_dual(m,root);save_system(m,file);CMFOC_Project('load',m);open_system(m);return
end
note(m,24,16,[m '    |    CMFOC 3.1   ·   无驱动实验    /    双击 Fast 编辑控制算法']);
note(m,24,75,'01    在线参数    ·    每 1 ms 将四个值送入快环，双击蓝色块改值');
names={'Reference','Gain','Bias','Limit'};
if foc,names={'Reference','LoadNm','IdRef','BusV'};end
for k=1:4
    y=135+60*(k-1);
    block(m,'Constant',names{k},[45 y 145 y+28],'Value',['cfg.' names{k}],...
        'OutDataTypeStr','single','SampleTime','0.001','BackgroundColor','lightBlue');
end
block(m,'Mux','Commands',[230 125 235 365],'Inputs','4','DisplayOption','bar');
for k=1:4,wire(m,[names{k} '/1'],['Commands/' num2str(k)]);end
block(m,'Outport','Request',[440 330 470 346]);wire(m,'Commands/1','Request/1');
block(m,'Constant','LED2',[45 420 145 450],'Value','0','SampleTime','0.001','OutDataTypeStr','single','BackgroundColor','lightBlue');
add_block('CMFOC31_lib/Board LED',[m '/LED'],'Position',[220 406 365 464]);
block(m,'Outport','Light',[440 427 470 443]);
wire(m,'LED2/1','LED/1');wire(m,'LED/1','Light/1');
note(m,565,75,'02    Normal 仿真    ·    实板由 ADC 中断调用 Fast');
block(m,'SubSystem','Offline',[590 216 770 274],'BackgroundColor','[0.82 0.95 0.88]','ContentPreviewEnabled','off');
p=[m '/Offline'];
block(p,'Inport','Request',[30 116 60 132]);
add_block('simulink/Signal Attributes/Rate Transition',[p '/FastRate'],'OutPortSampleTime','1/cfg.FastHz','Position',[130 105 205 143]);
if deng
    set_param([p '/FastRate'],'InitialCondition','single([0 0 0 cfg.BusV])');
    set_param([m '/LoadNm'],'Value','single(cfg.LoadNm)');
end
block(p,'SubSystem','Fast',[278 81 475 167],'BackgroundColor','[0.82 0.95 0.88]','ContentPreviewEnabled','off');
if foc
    cm31_virtual_foc([p '/Fast'],root,deng);
else
    fast([p '/Fast']);
end
block(p,'Scope','Result',[635 103 680 145]);
wire(p,'Request/1','FastRate/1');wire(p,'FastRate/1','Fast/1');wire(p,'Fast/1','Result/1');
logsignal(p,'Fast','SIM_FRAME');
note(p,25,18,'双击 Fast 修改算法    |    输出顺序与外部模式前 8 个量一致');
wire(m,'Commands/1','Offline/1');
a=Simulink.Annotation(m,'打开 Fast 算法');a.Position=[600 140];a.FontSize=13;
a.ClickFcn='open_system([bdroot ''/Offline/Fast''],''force'')';
note(m,565,340,'03    External 回读    ·    1 kHz    /    SDI 查看 BOARD_FRAME');
block(m,'Inport','Board',[595 427 625 443],'PortDimensions','12','SampleTime','0.001','OutDataTypeStr','single');
add_block('simulink/Signal Attributes/Signal Conversion',[m '/Snapshot'],'ConversionOutput','Signal copy','Position',[735 415 780 455]);
block(m,'Outport','Monitor',[955 427 985 443]);
wire(m,'Board/1','Snapshot/1');wire(m,'Snapshot/1','Monitor/1');
logsignal(m,'Snapshot','BOARD_FRAME');
if deng
    note(m,24,535,'1～8   Id、Iq、Iq*、测速 rpm、ia、J5 原始计数、故障码、母线 V    ·    实板仅采样，禁止驱动');
elseif foc
    note(m,24,535,'1～8   虚拟 Id、Iq、Iq*、轴速 rpm、ia、目标 rpm、负载 Nm、母线 V    ·    仅仿真电机');
else
    note(m,24,535,'1～4    算法输出、参考值、增益、偏置      5～8    ia、ib、母线电压、ABZ 计数');
end
note(m,24,580,'9～12    快环步数、峰值耗时 [μs]、超期次数、采样状态（1 有效）');
note(m,24,645,'04    具名参数    ·    编辑 PreRUN，保存后点「应用参数」。下方为通信接口，请勿直接编辑。');
block(m,'Constant','Calibration',[45 717 180 753],'Value','zeros(1,28)','OutDataTypeStr','single','SampleTime','0.001');
block(m,'Outport','Packet',[440 727 470 743]);wire(m,'Calibration/1','Packet/1');
block(m,'Inport','Applied',[595 727 625 743],'PortDimensions','27','SampleTime','0.001','OutDataTypeStr','single');
add_block('simulink/Signal Attributes/Signal Conversion',[m '/Readback'],'ConversionOutput','Signal copy','Position',[735 715 780 755]);
block(m,'Outport','Active',[955 727 985 743]);
wire(m,'Applied/1','Readback/1');wire(m,'Readback/1','Active/1');logsignal(m,'Readback','PARAM_FRAME');
set_param([m '/Offline'],'ContentPreviewEnabled','off');
set_param(m,'Location',[50 60 1220 800]);
save_system(m,file);CMFOC_Project('load',m);
open_system(m);
end

function fast(p)
note(p,25,15,'用户算法区   |   保留 Tune 和 Data 接口，可替换中间模块');
block(p,'Inport','Tune',[30 162 60 178],'PortDimensions','4','OutDataTypeStr','single','SampleTime','1/cfg.FastHz');
block(p,'Demux','Split',[125 80 130 260],'Outputs','4');
wire(p,'Tune/1','Split/1');
block(p,'Product','Scale',[240 98 300 152]);
block(p,'Sum','Add',[395 112 435 158],'Inputs','++','IconShape','rectangular');
wire(p,'Split/1','Scale/1');wire(p,'Split/2','Scale/2');wire(p,'Scale/1','Add/1');wire(p,'Split/3','Add/2');
block(p,'Abs','Magnitude',[235 225 300 255]);wire(p,'Split/4','Magnitude/1');
block(p,'Gain','Negative',[395 235 445 265],'Gain','single(-1)');wire(p,'Magnitude/1','Negative/1');
add_block('simulink/Discontinuities/Saturation Dynamic',[p '/Clamp'],'Position',[655 92 745 198]);
wire(p,'Magnitude/1','Clamp/1');wire(p,'Negative/1','Clamp/3');
block(p,'Mux','Frame',[850 80 855 600],'Inputs','4','DisplayOption','bar');
block(p,'Goto','Send',[225 49 325 73],'GotoTag','TUNE','ShowName','off');
wire(p,'Tune/1','Send/1');
block(p,'From','Copy',[500 263 600 287],'GotoTag','TUNE','ShowName','off');
add_block('simulink/Signal Routing/Selector',[p '/Echo'],'NumberOfDimensions','1',...
    'IndexMode','One-based','IndexOptionArray',{'Index vector (dialog)'},...
    'IndexParamArray',{'[1 2 3]'},'InputPortWidth','4','Position',[670 252 725 298]);
wire(p,'Copy/1','Echo/1');wire(p,'Echo/1','Frame/2');
block(p,'Gain','Trim',[480 116 595 156],'Gain','Tune_Trim','BackgroundColor','lightBlue');
wire(p,'Add/1','Trim/1');wire(p,'Trim/1','Clamp/2');wire(p,'Clamp/1','Frame/1');

block(p,'Constant','Axis',[35 350 135 380],'Value','uint8(cfg.Axis)');
block(p,'Constant','ADC Sim',[35 420 135 450],'Value','single([0 0 24])');
add_block('CMFOC31_lib/Board ADC',[p '/ADC'],'Position',[300 330 470 470]);
wire(p,'Axis/1','ADC/1');wire(p,'ADC Sim/1','ADC/2');wire(p,'ADC/1','Frame/3');
block(p,'Constant','Count Sim',[35 535 135 565],'Value','int32(0)');
block(p,'Constant','Index Sim',[35 595 135 625],'Value','uint32(0)');
add_block('CMFOC31_lib/Board ABZ',[p '/ABZ'],'Position',[300 475 470 625]);
wire(p,'Axis/1','ABZ/1');wire(p,'Count Sim/1','ABZ/2');wire(p,'Index Sim/1','ABZ/3');
block(p,'DataTypeConversion','Single',[575 493 655 533],'OutDataTypeStr','single');
block(p,'Terminator','Unused Z',[570 578 590 598]);
wire(p,'ABZ/1','Single/1');wire(p,'ABZ/2','Unused Z/1');wire(p,'Single/1','Frame/4');
block(p,'Outport','Data',[930 313 960 329],'PortDimensions','8','OutDataTypeStr','single');
wire(p,'Frame/1','Data/1');
end
function block(p,type,name,pos,varargin)
add_block(['built-in/' type],[p '/' name],'Position',pos,varargin{:});
end
function wire(p,a,b)
add_line(p,a,b,'autorouting','on');
end
function note(p,x,y,s)
a=Simulink.Annotation(p,s);a.Position=[x y];a.FontSize=12;
end
function logsignal(p,name,s)
ph=get_param([p '/' name],'PortHandles');set_param(ph.Outport,'Name',s,'DataLogging','on');
end
