function cm31_deng_path(p,ctrl,root)
% 单路采样、测速、保护与图形化双环，实板占空比仅留在 RAM。
set_param(ctrl,'Position',[905 90 1095 240]);
for h=reshape(find_system(ctrl,'SearchDepth',1,'FindAll','on','Type','annotation'),1,[])
    a=get_param(h,'Object');
    if contains(a.Text,'ABZ'),a.Text='M1   |   AS5600 有感双环 FOC    ·    电流 20 kHz    ·    调速 1 kHz';end
    if contains(a.Text,'10000'),a.Text='电角度 rad，电流 A，母线 V，转速 rpm。J5 每圈 4096 计数，电角零位与方向见 PreRUN。';end
end
note(20,'M1   |   单机闭环    ·    Normal 使用 PMSM，目标端使用 ADC 与 J5，禁止驱动');
add_block('built-in/Inport',[p '/Tune'],'SampleTime','0.00005','PortDimensions','4','OutDataTypeStr','single','Position',[40 260 70 276]);
add_block('built-in/From',[p '/Duty'],'GotoTag','M1_DUTY','Position',[25 102 110 134]);
add_block('built-in/UnitDelay',[p '/PWM 延迟'],'InitialCondition','single([0.5 0.5 0.5])','SampleTime','0.00005','Position',[144 98 202 138]);
names={'M1 采样与单机对象','J5 AS5600 测速','斜坡与保护'};
files={'deng_sample','deng_encoder','deng_guard'};
pos=[248 85 405 217;451 105 585 197;630 85 770 217];
for k=1:3
    path=[p '/' names{k}];
    add_block('simulink/User-Defined Functions/MATLAB Function',path,'Position',pos(k,:),'BackgroundColor','[0.85 0.94 0.96]');
    c=find(sfroot,'-isa','Stateflow.EMChart','Path',path);
    c.Script=fileread(fullfile(root,'tools',[files{k} '.m']));
    v=find(c,'-isa','Stateflow.Data','Name','FOC');v.Scope='Parameter';
end
add_block('built-in/Reshape',[p '/Samples'],'OutputDimensionality','1-D array','Position',[810 100 860 136]);
add_block('built-in/Reshape',[p '/Status'],'OutputDimensionality','1-D array','Position',[810 296 860 332]);
add_block('built-in/Goto',[p '/Send'],'GotoTag','M1_DUTY','Position',[1135 99 1225 131]);
add_block('built-in/Mux',[p '/Pack'],'Inputs','3','DisplayOption','bar','Position',[1200 136 1205 350]);
add_block('built-in/Outport',[p '/Data'],'OutDataTypeStr','single','PortDimensions','8','Position',[1260 235 1290 251]);
w=@(u,v)add_line(p,u,v,'autorouting','on');
w('Duty/1','PWM 延迟/1');w('PWM 延迟/1','M1 采样与单机对象/1');
w('M1 采样与单机对象/1','J5 AS5600 测速/1');w('J5 AS5600 测速/1','斜坡与保护/1');
w('Tune/1','M1 采样与单机对象/2');w('Tune/1','斜坡与保护/2');
w('斜坡与保护/1','Samples/1');w('Samples/1','双环 FOC/1');w('双环 FOC/1','Send/1');
w('双环 FOC/2','Pack/1');w('双环 FOC/3','Pack/2');w('斜坡与保护/2','Status/1');w('Status/1','Pack/3');w('Pack/1','Data/1');
note(390,'PreRUN    |    Speed.IqMax 限制转矩电流，Protect 独立判断相峰值、持续过载和堵转。LoadNm 与 BusV 仅用于仿真。');
note(435,'Data    |    Id、Iq、Iq*、测速 rpm、ia、原始角度计数、锁存故障码、母线 V');
    function note(y,t)
        ann=Simulink.Annotation(p,t);ann.Position=[25 y];ann.FontSize=12;
    end
end
