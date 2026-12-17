function cm31_driver_library(lib)
d=fullfile(fileparts(mfilename('fullpath')),'drivers');
a=Simulink.Annotation(lib,'板级驱动   |   通道 1 = M1，2 = M2    ·    Normal 接仿真信号，ERT 调用 CMFOC3.1 驱动');
a.Position=[20 990];a.FontSize=12;
names={'ADC','ABZ','PWM','LED'};
desc={'同步采样 ia、ib、Vbus','32 位编码器与 Z 计数','受保护的三相比较值','PC13 低有效'};
for k=1:4
    p=[lib '/Board ' names{k}];x=20+207*(k-1);
    add_block('simulink/User-Defined Functions/MATLAB Function',p,...
        'Position',[x 1050 x+178 1160],'BackgroundColor','lightBlue','Description',desc{k});
    chart=find(sfroot,'-isa','Stateflow.EMChart','Path',p);
    chart.Script=fileread(fullfile(d,[names{k} '.m']));
    a=Simulink.Annotation(lib,desc{k});a.Position=[x 1200];a.FontSize=10;
end
end
