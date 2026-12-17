function cm31_driver_library(lib)
% 保留外部端口，封装只设置本实例的参数。通道 0 表示跟随输入。
d=fullfile(fileparts(mfilename('fullpath')),'drivers');
a=Simulink.Annotation(lib,'板级驱动   |   双击设置参数    ·    通道 1 = M1，2 = M2    ·    Normal 接仿真信号');
a.Position=[20 990];a.FontSize=12;
names={'ADC','ABZ','PWM','LED','AS5600'};
desc={'同步采样 ia、ib [A]、母线电压 [V]。仿真输入为三元素 single 向量。',...
    '四倍频计数 int32，Z 累计 uint32。仿真输入使用相同类型。',...
    '三相比较值范围 0.124～0.876。仅在本轴受保护窗口内写入，不使能桥臂。',...
    'PC13 低有效。输入 1 点亮，其他值熄灭。输出为逻辑命令。',...
    'M1 / J5，M2 / J6。端口 0 关闭。仿真接 [原始计数 磁场状态]。输出 [原始计数 机械角度 有效位 状态]，只用于监视。'};
inputs={{'axis','simABV'},{'axis','simCnt','simZ'},{'axis','duty'},{'on'},{'axis','simAS'}};
outputs={{'ABV'},{'count','Z'},{'ok'},{'state'},{'data'}};
for k=1:5
    p=[lib '/Board ' names{k}];x=20+207*mod(k-1,4);y=1040+165*floor((k-1)/4);
    add_block('built-in/Subsystem',p,'Position',[x y x+178 y+112],...
        'BackgroundColor','lightBlue','Description',desc{k});
    add_block('simulink/User-Defined Functions/MATLAB Function',[p '/Driver'],'Position',[275 40 455 240]);
    chart=find(sfroot,'-isa','Stateflow.EMChart','Path',[p '/Driver']);
    chart.Script=fileread(fullfile(d,[names{k} '.m']));
    mask=Simulink.Mask.create(p);
    mask.Type=['CM31 ' names{k}];mask.Description=desc{k};
    if k==4
        mask.addParameter('Name','AllowLED','Type','checkbox','Prompt','允许 LED2 亮灯','Value','on','Tunable','off');
        params={'uint8(AllowLED)'};
    else
        mask.addParameter('Name','PortSelect','Type','popup','TypeOptions',{'0','1','2'},...
            'Evaluate','on','Value','0','Prompt','通道选择   0 跟随输入  /  1 M1  /  2 M2','Tunable','off');
        params={'uint8(PortSelect-1)'};
    end
    if k==5
        mask.addParameter('Name','ZeroCount','Type','edit','Prompt','机械零位 [原始计数 0～4095]','Value','0','Tunable','off');
        mask.addParameter('Name','ReverseDir','Type','checkbox','Prompt','反向计角','Value','off','Tunable','off');
        mask.Initialization='validateattributes(ZeroCount,{''numeric''},{''real'',''scalar'',''integer'',''>='',0,''<'',4096});';
        params=[params {'uint16(ZeroCount)','uint8(ReverseDir)'}];
    end
    icon=sprintf('disp(''%s'');',names{k});
    labels=[inputs{k} params]; n=numel(labels);
    for j=1:n
        yy=round(40+200*(j-.5)/n);
        if j<=numel(inputs{k})
            name=labels{j};add_block('built-in/Inport',[p '/' name],'Position',[160 yy-8 190 yy+8]);
            icon=[icon sprintf('port_label(''input'',%d,''%s'');',j,name)]; %#ok<AGROW>
        else
            name=['Param' num2str(j)];
            add_block('built-in/Constant',[p '/' name],'Value',labels{j},'Position',[35 yy-13 190 yy+13],'ShowName','off');
        end
        add_line(p,[name '/1'],sprintf('Driver/%d',j),'autorouting','on');
    end
    for j=1:numel(outputs{k})
        name=outputs{k}{j}; yy=round(40+200*(j-.5)/numel(outputs{k}));
        add_block('built-in/Outport',[p '/' name],'Position',[525 yy-8 555 yy+8]);
        add_line(p,sprintf('Driver/%d',j),[name '/1'],'autorouting','on');
        icon=[icon sprintf('port_label(''output'',%d,''%s'');',j,name)]; %#ok<AGROW>
    end
    mask.Display=icon;
end
a=Simulink.Annotation(lib,'AS5600   |   J5 / J6   ·   12 位单圈机械角度与磁场诊断');
a.Position=[245 1245];a.FontSize=12;
end
