function CMFOC_StatusPanel(m,cfg,external)
% 在顶层右侧展开已存在的快照，避免跨越控制线路。只管理带专用 Tag 的显示块。
tag='CM31Status25';root=[m '/CM31_Status'];out=[m '/Offline/CM31_StatusPort'];
kind='Normal';
if external
    kind='Virtual';
    if cfg.AxisControl,kind='ABZ';end
    if cfg.ASDrive,kind='AS5600';end
    if cfg.SensorRead,kind=cfg.Target;end
    if cfg.Drive
        if cfg.Continuous,kind=[kind ' 连续'];else,kind=[kind ' 限时'];end
    end
end
if external && cfg.Drive
    message=['运行说明   /   ' kind '可驱动。连接前关闭两路开关，进入就绪后再使能。停机请关闭开关并确认轴已停稳。'];
elseif external
    message=['运行说明   /   ' kind ' 禁驱。控制器两路桥臂关闭。'];
else
    message='运行说明   /   Normal 运行仿真。外部模式按 PreRUN 选择目标，Drive 版本会驱动电机。';
end
for h=reshape(find_system(m,'SearchDepth',1,'FindAll','on','Type','annotation'),1,[])
    a=get_param(h,'Object');
    if strcmp(a.Text,'Normal 使用双机仿真。外部模式在板上运行同一虚拟对象，当前版本不向桥臂输出。') || startsWith(a.Text,'运行说明   /   ')
        a.Text=message;
    end
end
if getSimulinkBlockHandle(root)~=-1
    assert(strcmp(get_param(root,'Tag'),tag),'CM31_Status 名称冲突。');
    if strcmp(get_param(root,'UserData'),kind),return,end
end
blocks=find_system(m,'SearchDepth',1,'Type','Block','Tag',tag);
if getSimulinkBlockHandle(out)~=-1
    assert(strcmp(get_param(out,'Tag'),tag),'状态端口名称冲突。');
    blocks{end+1}=out;
end
for j=1:numel(blocks)
    ph=get_param(blocks{j},'PortHandles');
    for h=ph.Inport(:)'
        line=get_param(h,'Line');if line~=-1,delete_line(line);end
    end
end
for j=1:numel(blocks),delete_block(blocks{j});end
width=12;
if external
    src='Snapshot';pos=[810 593 865 617];
else
    add_block('built-in/Outport',out,'Tag',tag,'Position',[655 219 700 241],'ShowName','off');
    add_line([m '/Offline'],'Fast/1','CM31_StatusPort/1','autorouting','on');
    width=8;src='Offline';pos=[730 278 767 302];
end
add_block('built-in/Goto',[m '/CM31_StatusTx'],'GotoTag','CM25','Tag',tag,'ShowName','off','Position',pos);
add_line(m,[src '/1'],'CM31_StatusTx/1','autorouting','on');
add_block('built-in/From',[m '/CM31_StatusRx'],'GotoTag','CM25','Tag',tag,'ShowName','off','Position',[1000 254 1050 276]);
add_block('built-in/SubSystem',root,'Tag',tag,'UserData',kind,'Position',[1080 85 1150 435],...
    'BackgroundColor','[0.80 0.92 0.95]','ShowName','off','ShowPortLabels','none');
mask=Simulink.Mask.create(root);
mask.Display='disp(''状态'')';
idx=[1 2 3 6 8];labels={'给定 rpm','M1 转速 rpm','M1 Iq (A)','M2 Iq (A)','故障码'};
note=kind;
if external && cfg.AxisControl
    idx=[11 2 3 6 8];labels{1}='运行状态';
    note=sprintf('%s\n1 就绪   2 等待   3 / 4 定位与扫角\n6 停稳   7 停机   8 闭环   9 结束\n10 故障   11 缺角度   23 / 24 M2 定位',kind);
elseif external && cfg.SensorRead
    note='AS5600 采集 · 本栏为仿真值';
end
set_param(root,'AttributesFormatString',note);
add_block('built-in/Inport',[root '/Frame'],'Position',[20 293 50 307]);
add_line(m,'CM31_StatusRx/1','CM31_Status/1');
add_block('built-in/Demux',[root '/Split'],'Outputs',num2str(width),'Position',[100 30 105 570]);
add_line(root,'Frame/1','Split/1');
for k=1:width
    y=round(30+(k-.5)*540/width);
    name=sprintf('Col%d',k);block=[root '/' name];
    if ismember(k,idx)
        add_block('built-in/Outport',block,'Position',[285 y-7 320 y+7]);
    else
        add_block('built-in/Terminator',block,'Position',[200 y-6 212 y+6]);
    end
    add_line(root,sprintf('Split/%d',k),[name '/1'],'autorouting','on');
end
% 固定按列顺序分配输出，驱动模式的状态码取第 11 列。
[~,order]=sort(idx);
ports=get_param(root,'PortHandles');
for k=1:5
    name=sprintf('CM31_Value%d',k);xy=get_param(ports.Outport(k),'Position');y=xy(2);
    add_block('simulink/Sinks/Display',[m '/' name],'Tag',tag,'Position',[1190 y-15 1330 y+15],...
        'ShowName','off','AttributesFormatString',labels{order(k)});
    add_line(m,sprintf('CM31_Status/%d',k),[name '/1'],'autorouting','on');
end
end
