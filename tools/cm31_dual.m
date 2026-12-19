function cm31_dual(m,root)
% 统一模型。顶层是四通道面板，所有控制器直接保存在同一个 SLX 内。
src='CM31_M1_XCP';
if ~bdIsLoaded(src)
    load_system(fullfile(root,'Examples','ABZ',[src '.slx']));
    cleanup=onCleanup(@()close_system(src,0));
end
base=[src '/离线闭环/双环 FOC/'];
note(m,28,14,17,'CMFOC 3.1    /    双电机 FOC 实验台');
note(m,28,57,11,'仿真先打开 M1，再点运行。在线操作可设停止时间 inf。对拖请先在 PreRUN 设 coupled = true。');
note(m,30,116,13,'M1    速度控制   ·   rpm');
note(m,30,284,13,'M2    制动电流   ·   A');
names={'M1_Enable','Reference','M2_Enable','LoadA'};
vals={'0','cfg.Reference','0','single(cfg.LoadA)'};
ys=[178 237 346 405];
for i=1:4
    y=ys(i);
    blk(m,'Constant',names{i},[257 y-16 395 y+16],'Value',vals{i},'OutDataTypeStr','single','SampleTime','0.001','BackgroundColor','lightBlue');
    if mod(i,2)
        sw=blk(m,'SliderSwitchBlock',['Switch' num2str(ceil(i/2))],[30 y-22 204 y+22],'ShowName','off','LabelPosition','Hide');
        states=get_param(sw,'States');states(1).Label='关';states(2).Label='开';
        binding=Simulink.HMI.ParamSourceInfo;binding.BlockPath=Simulink.BlockPath([m '/' names{i}]);binding.ParamName='Value';
        set_param(sw,'Binding',binding,'States',states);
    else
        if i==2,t='目标转速  →';else,t='制动电流  →';end
        note(m,66,y-12,12,t);
    end
end
blk(m,'Mux','Commands',[454 143 459 440],'Inputs','4','DisplayOption','bar','ShowName','off');
for k=1:4,w(m,[names{k} '/1'],['Commands/' num2str(k)]);end
blk(m,'Outport','Request',[539 391 569 407],'Port','1');
blk(m,'SubSystem','Offline',[540 255 717 327],'ShowName','off','BackgroundColor','[0.80 0.92 0.95]','ContentPreviewEnabled','off');
panel=[m '/Offline'];set_param(panel,'AttributesFormatString','双机算法与对象');
blk(panel,'Inport','Request',[30 142 60 158]);
w(m,'Commands/1','Offline/1');w(m,'Commands/1','Request/1');
a=note(m,540,183,12,'打开双机控制框图');
a.ClickFcn='open_system([bdroot ''/Offline/Fast''],''force'')';
note(m,775,109,13,'控制算法    /    点击进入');
paths={'M1 速度环','M1 电流环','M2 力矩电流环','双机 PMSM','使能与保护'};
titles={'01   M1 速度环      1 kHz','02   M1 电流环    20 kHz','03   M2 电流环    20 kHz','04   双机耦合与采样','05   使能、限流与保护'};
for i=1:numel(paths)
    a=note(m,775,107+i*53,12,titles{i});
    a.ClickFcn=sprintf('open_system([bdroot ''/Offline/Fast/%s''],''force'')',paths{i});
end
a=note(m,775,425,12,'打开当前 PreRUN.m');
a.ClickFcn='edit(fullfile(fileparts(get_param(bdroot,''FileName'')),''PreRUN.m''))';
note(m,30,485,11,'SIM_FRAME  /  BOARD_FRAME     1 速度给定    2 转速    3 M1 Iq    4 ia    5 M2 Iq*    6 M2 Iq    7 M1 Id    8 故障');
note(m,30,525,11,'Normal 使用双机仿真。外部模式在板上运行同一虚拟对象，当前版本不向桥臂输出。');
note(m,30,595,12,'XCP    /    通信与参数回读    ·    保持默认设置');
blk(m,'Constant','LED2',[36 642 119 672],'Value','0','SampleTime','0.001','OutDataTypeStr','single');
add_block('CMFOC31_lib/Board LED',[m '/LED'],'Position',[197 628 342 686]);
blk(m,'Outport','Light',[444 649 474 665],'Port','2');
w(m,'LED2/1','LED/1');w(m,'LED/1','Light/1');
blk(m,'Constant','Calibration',[36 726 175 760],'Value','zeros(1,28)','OutDataTypeStr','single','SampleTime','0.001');
blk(m,'Outport','Packet',[444 735 474 751]);w(m,'Calibration/1','Packet/1');
for i=1:2
    in={'Board','Applied'};out={'Monitor','Active'};copy={'Snapshot','Readback'};logs={'BOARD_FRAME','PARAM_FRAME'};dim={'12','27'};
    y=571+i*86;
    blk(m,'Inport',in{i},[572 y-8 602 y+8],'PortDimensions',dim{i},'SampleTime','0.001','OutDataTypeStr','single');
    add_block('simulink/Signal Attributes/Signal Conversion',[m '/' copy{i}],'ConversionOutput','Signal copy','Position',[695 y-20 745 y+20]);
    blk(m,'Outport',out{i},[955 y-8 985 y+8]);
    w(m,[in{i} '/1'],[copy{i} '/1']);w(m,[copy{i} '/1'],[out{i} '/1']);logline(m,copy{i},logs{i});
end
set_param([m '/Monitor'],'Port','3');
add_block('simulink/Signal Attributes/Rate Transition',[panel '/FastRate'],'OutPortSampleTime','1/cfg.FastHz','Position',[121 130 200 170]);
blk(panel,'SubSystem','Fast',[280 106 475 194],'ContentPreviewEnabled','off','BackgroundColor','lightBlue');
blk(panel,'Scope','Result',[655 129 701 171]);
fast([panel '/Fast'],base,root);
w(panel,'Request/1','FastRate/1');w(panel,'FastRate/1','Fast/1');w(panel,'Fast/1','Result/1');logline(panel,'Fast','SIM_FRAME');
a=note(panel,40,30,14,'进入双机算法   ·   速度环、电流环、耦合对象');
a.ClickFcn='open_system([bdroot ''/Offline/Fast''],''force'')';
for q={panel,[panel '/Fast'],[panel '/Fast/M1 电流环'],[panel '/Fast/M2 力矩电流环']}
    set_param(q{1},'ContentPreviewEnabled','off');
end
cm31_dual_logging(m);
set_param(m,'StopTime','2','Location',[45 55 1190 885],'ZoomFactor','FitSystem');
end

function fast(p,base,root)
note(p,24,12,14,'控制信号流    /    同名标签在本层相连。M2 只接受电流给定。');
blk(p,'Inport','Tune',[32 142 62 158],'SampleTime','0.00005','PortDimensions','4','OutDataTypeStr','single');
blk(p,'Goto','Cmd',[100 136 190 164],'GotoTag','CMD','ShowName','off');w(p,'Tune/1','Cmd/1');
chart(p,'双机 PMSM',[355 86 532 230],root,'dual_plant');
chart(p,'使能与保护',[826 79 997 239],root,'dual_enable');
for i=1:2
    tag=['PWM' num2str(i)];y=104+(i-1)*36;
    blk(p,'From',tag,[206 y-10 275 y+10],'GotoTag',tag,'ShowName','off');
    blk(p,'UnitDelay',['Z' num2str(i)],[294 y-13 324 y+13],'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','ShowName','off');
    w(p,[tag '/1'],['Z' num2str(i) '/1']);w(p,['Z' num2str(i) '/1'],['双机 PMSM/' num2str(i)]);
end
% 电机状态延迟一拍，避免使能和电流反馈构成代数环。
for i=1:2
    tag=['EN' num2str(i)];y=176+(i-1)*36;
    blk(p,'From',tag,[206 y-10 275 y+10],'GotoTag',tag,'ShowName','off');
    blk(p,'UnitDelay',['E' num2str(i)],[294 y-13 324 y+13],'InitialCondition','single(0)','SampleTime','0.00005','ShowName','off');
    w(p,[tag '/1'],['E' num2str(i) '/1']);w(p,['E' num2str(i) '/1'],['双机 PMSM/' num2str(i+2)]);
end
tags(p,'双机 PMSM',{}, {'ADC1','ADC2','RPM'});
tags(p,'使能与保护',{'CMD','ADC1','ADC2','RPM'},{'REF','IQ2','EN1','EN2','FAULT'});
copyloop(base,p,'速度控制环路','M1 速度环',[181 327 376 435],false);
tags(p,'M1 速度环',{'REF','RPM','EN1'},{'IQ1'});
for i=1:2
    names={'M1 电流环','M2 力矩电流环'};name=names{i};n=num2str(i);
    y=323+(i-1)*197;
    blk(p,'SubSystem',name,[697 y 903 y+117],'BackgroundColor',pick(i),'ContentPreviewEnabled','off');
    inner([p '/' name],base,i);
    tags(p,name,{['ADC' n],['IQ' n],['EN' n]},{['PWM' n],['ID' n],['IQFB' n],['IA' n]});
end
note(p,37,520,12,'M2 的 Iq 给定来自使能与保护。');
note(p,37,561,12,'M1 关断时，M2 同步卸载。');
blk(p,'Mux','Pack',[1240 176 1245 600],'Inputs','8','DisplayOption','bar');
tags(p,'Pack',{'REF','RPM','IQFB1','IA1','IQ2','IQFB2','ID1','FAULT'},{});
blk(p,'Outport','Data',[1315 380 1345 396],'PortDimensions','8','OutDataTypeStr','single');w(p,'Pack/1','Data/1');
end

function inner(p,base,i)
note(p,26,20,14,'电流控制    /    采样 → Clarke → Park → 电流 PI → 逆 Park → SVPWM');
note(p,26,63,11,'输入为 ia、ib、母线电压、电角度。d 轴给定为零，q 轴给定由外层送入。');
blk(p,'Inport','采样',[35 210 65 226],'PortDimensions','4','OutDataTypeStr','single');
blk(p,'Demux','分量',[110 111 115 325],'Outputs','[2 1 1]');
w(p,'采样/1','分量/1');tags(p,'分量',{},{'AB','BUS','ANGLE'});
blk(p,'Inport','Iq 给定',[30 397 60 413],'OutDataTypeStr','single');tags(p,'Iq 给定',{},{'QREF'});
blk(p,'Inport','使能',[30 472 60 488],'OutDataTypeStr','single');tags(p,'使能',{},{'RUN'});
blk(p,'Constant','Id 给定',[30 540 92 570],'Value','single(0)');tags(p,'Id 给定',{},{'DREF'});
src={'双相重构与 Clarke','Park 变换','Controller 双轴电流调节','逆 Park 变换','电压归一化与 SVPWM','Sin Cos'};
dst={'01 采样与 Clarke','02 Park','03 电流调节器','04 逆 Park','05 逆变器 SVPWM','电角度 sin cos'};
ins={{'AB'},{'ALBE','TRIG'},{'DREF','QREF','DQ','RUN'},{'VDQ','TRIG'},{'VAB','BUS'},{'ANGLE'}};
outs={'ALBE','DQ','VDQ','VAB','DUTY','TRIG'};
pos=[385 124;770 124;1200 124;385 381;775 381;385 611];
for j=1:6
    x=pos(j,1);y=pos(j,2);
    copyloop(base,p,src{j},dst{j},[x y x+167 y+144],i==2);
    if j==1 || j==4
        tags(p,dst{j},ins{j},{});
    elseif j==2 || j==5
        tags(p,dst{j},{'',ins{j}{2}},outs(j));
        w(p,[dst{j-1} '/1'],[dst{j} '/1']);
    else
        tags(p,dst{j},ins{j},outs(j));
    end
end
blk(p,'Demux','DQ反馈',[1210 465 1215 583],'Outputs','2');tags(p,'DQ反馈',{'DQ'},{});
blk(p,'Demux','AB反馈',[1210 617 1215 727],'Outputs','2');tags(p,'AB反馈',{'AB'},{});
blk(p,'Terminator','ib',[1313 689 1333 709]);w(p,'AB反馈/2','ib/1');
names={'占空比','Id','Iq','ia'};ys=[393 494 554 645];sources={'','DQ反馈/1','DQ反馈/2','AB反馈/1'};
for k=1:4
    y=ys(k);blk(p,'Outport',names{k},[1310 y-8 1340 y+8]);
    if k==1,tags(p,names{k},{'DUTY'},{});else,w(p,sources{k},[names{k} '/1']);end
end
end
function copyloop(base,p,src,dst,pos,m2)
q=[p '/' dst];
add_block([base src],q,'Position',pos,'ContentPreviewEnabled','off','BackgroundColor',pick(1+m2));
for h=find_system(q,'BlockType','Gain')'
    expr=get_param(h{1},'Gain');
    for key={'Speed.Kp','Speed.Ki','Current.Kpd','Current.Kid','Current.Kpq','Current.Kiq'}
        if contains(expr,['FOC.' key{1}])
            name=['Tune_' strrep(key{1},'.','')];
            if m2,name=strrep(name,'Current','M2');end
            expr=strrep(expr,['FOC.' key{1}],name);
            set_param(h{1},'Gain',expr,'BackgroundColor','lightBlue');
        end
    end
end
if m2
    for h=find_system(q,'Type','block')'
        info=get_param(h{1},'DialogParameters');if ~isstruct(info),continue,end
        fields=fieldnames(info);
        for k=1:numel(fields)
            a=get_param(h{1},fields{k});
            if ischar(a)&&contains(a,'FOC.Current.'),set_param(h{1},fields{k},strrep(a,'FOC.Current.','FOC.M2.Current.'));end
        end
    end
end
end
function chart(p,n,pos,root,f)
path=[p '/' n];
add_block('simulink/User-Defined Functions/MATLAB Function',path,'Position',pos,'BackgroundColor','[0.94 0.93 0.85]');
c=find(sfroot,'-isa','Stateflow.EMChart','Path',path);
c.Script=fileread(fullfile(root,'tools',[f '.m']));
v=find(c,'-isa','Stateflow.Data','Name','FOC');v.Scope='Parameter';
for v=reshape(find(c,'-isa','Stateflow.Data','Scope','Output'),1,[]),v.DataType='single';end
if strcmp(f,'dual_plant')
    for key={'a','b'}
        v=find(c,'-isa','Stateflow.Data','Name',key{1});v.Props.Array.Size='4';v.DataType='single';
    end
end
end
function tags(p,n,ins,outs)
ph=get_param([p '/' n],'PortHandles');
for side=1:2
    if side==1,keys=ins;ports=ph.Inport;type='From';dx=-110;else,keys=outs;ports=ph.Outport;type='Goto';dx=28;end
    for k=1:numel(keys)
        if isempty(keys{k}),continue,end
        xy=get_param(ports(k),'Position');x=xy(1)+dx;y=xy(2);
        h=blk(p,type,[type keys{k}],[x y-10 x+78 y+10],'MakeNameUnique','on','GotoTag',keys{k},'ShowName','off');
        a=get_param(h,'PortHandles');
        if side==1,add_line(p,a.Outport,ports(k));else,add_line(p,ports(k),a.Inport);end
    end
end
end
function c=pick(i)
colors={'[0.81 0.93 0.98]','[0.83 0.95 0.86]'};c=colors{i};
end
function h=blk(p,t,n,xy,varargin)
h=add_block(['built-in/' t],[p '/' n],'Position',xy,varargin{:});
end
function w(p,u,v)
add_line(p,u,v,'autorouting','on');
end
function a=note(p,x,y,size,t)
a=Simulink.Annotation(p,t);a.Position=[x y];a.FontSize=size;
end
function logline(p,n,t)
a=get_param([p '/' n],'PortHandles');set_param(a.Outport,'Name',t,'DataLogging','on');
end
