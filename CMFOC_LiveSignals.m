function CMFOC_LiveSignals(m,b)
% 仅在外部模式配置中展开读回向量。Normal 恢复时删除本工具创建的分支。
block=[m '/CM31_Live'];tag='CM31AutoWatchV1';
if getSimulinkBlockHandle(block)~=-1
    assert(strcmp(get_param(block,'Tag'),tag),'CM31_Live 名称冲突。');
    ph=get_param(block,'PortHandles');line=get_param(ph.Inport,'Line');
    if line~=-1,delete_line(line);end
    delete_block(block);
end
if isempty(b),return,end
file=fullfile(b,'schema.json');
if ~isfile(file),return,end
s=jsondecode(fileread(file));
if ~isfield(s,'watch') || isempty(s.watch),return,end
base=CMFOC_WaveNames;
if all(ismember({s.watch.name},base(13:15))),return,end
add_block('built-in/SubSystem',block,'Position',[860 815 990 855],'Tag',tag,'BackgroundColor','lightBlue');
add_block('built-in/Inport',[block '/Frame'],'Position',[25 280 55 294]);
add_block('built-in/Demux',[block '/Split'],'Outputs','27','Position',[95 20 100 560]);
add_line(block,'Frame/1','Split/1');
p=get_param([block '/Split'],'PortHandles');
for j=1:27
    n=sprintf('End%d',j);y=20*j;
    add_block('built-in/Terminator',[block '/' n],'Position',[360 y 380 y+10]);
    add_line(block,sprintf('Split/%d',j),[n '/1']);
end
% 限制额外 DAQ 项，仅展开用户新增通道，模板内置反馈仍保留在帧中。
count=0;
for w=reshape(s.watch,1,[])
    if ismember(w.name,base(13:15)),continue,end
    count=count+1;
    if count>4
        warning('CMFOC:Watch','前四个自选信号实时记录，其余在停止后按名称展开。');break
    end
    set_param(p.Outport(w.column),'DataLogging','on','DataLoggingNameMode','Custom','DataLoggingName',w.name);
end
if count==0,delete_block(block);return,end
add_line(m,'Readback/1','CM31_Live/1','autorouting','on');
end
