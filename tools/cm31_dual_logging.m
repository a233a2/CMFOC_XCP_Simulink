function cm31_dual_logging(m)
% 修改模型生成时的记录点，无需改变 8 路快环输出和外部模式 DAQ。
p=[m '/Offline/Fast'];names=CMFOC_WaveNames;
ph=get_param([p '/Pack'],'PortHandles');
for i=1:8
    h=get_param(get_param(ph.Inport(i),'Line'),'SrcPortHandle');
    mark(h,names{i});
end
ph=get_param([p '/M1 速度环'],'PortHandles');mark(ph.Outport(1),names{13});
ph=get_param([p '/M2 力矩电流环'],'PortHandles');
mark(ph.Outport(2),names{14});mark(ph.Outport(4),names{15});
for path={'/Offline/Fast','/Snapshot','/Readback'}
    ph=get_param([m path{1}],'PortHandles');set_param(ph.Outport,'DataLogging','off');
end
for h=reshape(find_system(m,'SearchDepth',1,'FindAll','on','Type','annotation'),1,[])
    a=get_param(h,'Object');
    if contains(a.Text,'SIM_FRAME  /  BOARD_FRAME')
        a.Text='数据检查器    /    运行后点选波形';
        a.Position=[30 485];
    end
end
labels={'转速对比','M1 电流','M2 加载','相电流 ia','全部信号'};
for k=1:numel(labels)
    a=Simulink.Annotation(m,labels{k});a.FontSize=12;a.Position=[190+138*k 485];
    a.ClickFcn=sprintf('CMFOC_Waves(bdroot,%d)',k);
end
end
function mark(h,name)
set_param(h,'DataLoggingNameMode','Custom','DataLoggingName',name,'DataLogging','on');
end
