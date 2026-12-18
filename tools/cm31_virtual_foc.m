function cm31_virtual_foc(p,root,deng)
% 只在创建时复制图形化控制器。新项目随后直接编辑自己的子系统。
src='CM31_M1_XCP';
f=fullfile(root,'Examples','ABZ',[src '.slx']);
if ~bdIsLoaded(src)
    load_system(f);cleanup=onCleanup(@()close_system(src,0));
else
    assert(strcmpi(get_param(src,'FileName'),f)&&strcmp(get_param(src,'Dirty'),'off')&&...
        strcmp(get_param(src,'SimulationStatus'),'stopped')&&strcmp(get_param(src,'ExtModeConnected'),'off'),...
        '请先关闭其他例程，或保存并断开 ABZ 模型。');
end
ctrl=[p '/双环 FOC'];
add_block([src '/离线闭环/双环 FOC'],ctrl,'Position',[600 120 810 270],'ContentPreviewEnabled','off');
g=find_system(ctrl,'BlockType','Gain');
fields={'Speed.Kp','Speed.Ki','Current.Kpd','Current.Kid','Current.Kpq','Current.Kiq'};
for i=1:6
    hit=g(cellfun(@(h)contains(get_param(h,'Gain'),['FOC.' fields{i}]),g));
    assert(isscalar(hit),'无法定位 %s',fields{i});
    expr=['Tune_' strrep(fields{i},'.','')];
    if i==2,expr=[expr '*single(0.001)'];elseif mod(i,2)==0,expr=[expr '*single(0.00005)'];end
    set_param(hit{1},'Gain',expr,'BackgroundColor','lightBlue');
end
if nargin>=3 && deng,cm31_deng_path(p,ctrl,root);return,end
a=Simulink.Annotation(p,'20 kHz 电流环    /    1 kHz 速度环    ·    虚拟双机对拖，三相占空比仅送入 PMSM 仿真对象');
a.Position=[25 20];a.FontSize=13;
add_block('built-in/Inport',[p '/Tune'],'SampleTime','0.00005','PortDimensions','4','OutDataTypeStr','single','Position',[65 216 95 232]);
add_block('built-in/From',[p '/Duty'],'GotoTag','VIRTUAL_DUTY','Position',[20 112 135 144]);
add_block('built-in/UnitDelay',[p '/PWM 延迟'],'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','Position',[173 108 233 148]);
plant=[p '/双机等效 PMSM'];
add_block('simulink/User-Defined Functions/MATLAB Function',plant,'Position',[290 80 462 272],'BackgroundColor','[1 0.91 0.78]');
c=find(sfroot,'-isa','Stateflow.EMChart','Path',plant);
c.Script=fileread(fullfile(root,'tools','virtual_pmsm.m'));
v=find(c,'-isa','Stateflow.Data','Name','FOC');v.Scope='Parameter';
v=find(c,'-isa','Stateflow.Data','Name','x');v.Props.Array.Size='[9 1]';v.DataType='single';
add_block('built-in/Reshape',[p '/Samples'],'OutputDimensionality','1-D array','Position',[495 80 540 130]);
add_block('built-in/Goto',[p '/Send'],'GotoTag','VIRTUAL_DUTY','Position',[910 129 1030 161]);
add_block('built-in/Mux',[p '/Pack'],'Inputs','5','DisplayOption','bar','Position',[1080 184 1085 454]);
add_block('built-in/Outport',[p '/Data'],'OutDataTypeStr','single','PortDimensions','8','Position',[1160 311 1190 327]);
wire=@(u,v)add_line(p,u,v,'autorouting','on');
wire('Duty/1','PWM 延迟/1');wire('PWM 延迟/1','双机等效 PMSM/1');wire('Tune/1','双机等效 PMSM/2');
wire('双机等效 PMSM/1','Samples/1');wire('Samples/1','双环 FOC/1');wire('双环 FOC/1','Send/1');
wire('双环 FOC/2','Pack/1');wire('双环 FOC/3','Pack/2');
for k=2:4
    wire(sprintf('双机等效 PMSM/%d',k),sprintf('Pack/%d',k+1));
end
wire('Pack/1','Data/1');
a=Simulink.Annotation(p,'Data    |    Id、Iq、Iq*、转速、ia、转速给定、负载转矩、母线电压');
a.Position=[25 490];a.FontSize=12;
end
