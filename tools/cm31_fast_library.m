function cm31_fast_library(lib)
% 20 kHz 驱动接口。BSP 负责采样与保护，模型只处理标定后的物理量。
a=Simulink.Annotation(lib,'20 kHz    |    控制器接口    ·    输入 9 路 single，输出三相占空比');
a.FontSize=13;a.Position=[20 545];
names={'Phase ADC','Rotor feedback','References','Fast inputs'};
labels={'ia ib','Vbus','Theta','rpm','Target','IdRef','Closed','Run'};
for k=1:4
    left=45+195*(k-1);
    p=[lib '/' names{k}];
    add_block('built-in/Subsystem',p,'Position',[left 595 left+140 795],...
        'BackgroundColor','[0.84 0.96 0.92]','ContentPreviewEnabled','off');
    add_block('built-in/Inport',[p '/Frame'],'PortDimensions','9','OutDataTypeStr','single',...
        'SampleTime','0.00005','Position',[35 259 65 275]);
    if k==4
        add_block('built-in/Demux',[p '/Split'],'Outputs','[2 1 1 1 1 1 1 1]',...
            'Position',[190 68 196 468]);
    else
        indices={'[1 2 3]','[4 5]','[6 7 8 9]'};
        widths={'[2 1]','[1 1]','[1 1 1 1]'};
        add_block('simulink/Signal Routing/Selector',[p '/Fields'],'NumberOfDimensions','1',...
            'IndexMode','One-based','IndexOptionArray',{'Index vector (dialog)'},...
            'IndexParamArray',indices(k),'InputPortWidth','9','Position',[106 248 146 288]);
        add_block('built-in/Demux',[p '/Split'],'Outputs',widths{k},'Position',[190 168 196 368]);
        add_line(p,'Frame/1','Fields/1');add_line(p,'Fields/1','Split/1');
    end
    if k==4,add_line(p,'Frame/1','Split/1');end
    sets={1:2,3:4,5:8,1:8};
    h=get_param([p '/Split'],'PortHandles');
    for j=1:numel(sets{k})
        name=labels{sets{k}(j)};
        pos=get_param(h.Outport(j),'Position');y=pos(2);
        add_block('built-in/Outport',[p '/' name],'Position',[320 y-8 350 y+8]);
        add_line(p,sprintf('Split/%d',j),[name '/1']);
    end
    a=Simulink.Annotation(p,'ia ib [A]  ·  Vbus [V]  ·  电角度 [rad]  ·  M1 速度 [rpm]  ·  M2 给定为 Iq [A]');
    a.Position=[20 15];
end
p=[lib '/PWM ABC'];
add_block('built-in/Subsystem',p,'Position',[45 864 185 924],...
    'BackgroundColor','[1 0.91 0.78]','ContentPreviewEnabled','off');
add_block('built-in/Inport',[p '/Duty'],'PortDimensions','3','OutDataTypeStr','single',...
    'SampleTime','0.00005','Position',[40 100 70 116]);
add_block('built-in/Outport',[p '/ABC'],'Position',[260 100 290 116]);
add_line(p,'Duty/1','ABC/1');
a=Simulink.Annotation(p,'ABC 占空比送至驱动层。硬件端检查范围和写入窗口，模型不直接使能桥臂。');
a.Position=[20 20];
end
