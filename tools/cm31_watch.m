function map=cm31_watch(m,abz,n)
% 只改生成副本。使用端口记录标记，保持用户模型及其线路不变。
root=[m '/Offline/Fast'];
p=find_system(root,'FindAll','on','LookUnderMasks','all','FollowLinks','on',...
    'Type','port','PortType','outport','DataLogging','on');
fixed=CMFOC_WaveNames;
map=struct('name',{},'source',{},'port',{},'column',{},'field',{},'task',{});
for h=p(:)'
    parent=get_param(h,'Parent');rel=parent(numel(root)+2:end);
    k=get_param(h,'PortNumber');
    label=get_param(h,'Name');
    if strcmp(get_param(h,'DataLoggingNameMode'),'Custom'),label=get_param(h,'DataLoggingName');end
    if startsWith(rel,'From') && ~contains(rel,'/') && ismember(label,fixed(1:8)),continue,end
    if isempty(label),label=sprintf('%s [%d]',rel,k);end
    assert(~ismember(label,[fixed(1:12) {map.name}]),'监视名称重复，请设置独立记录名：%s',label);
    task='CM31_Task';path=rel;
    if abz
        prefix={'M1 电流环','M1 速度环','M2 力矩电流环'};dst={'Current','Speed','Current'};
        idx=find(strcmp(rel,prefix)|startsWithEach(rel,prefix),1);
        assert(~isempty(idx),'ABZ 仅支持三套控制环内的信号：%s',rel);
        if idx==3,task='CM31_Load';end
        path=[dst{idx} rel(numel(prefix{idx})+1:end)];
    end
    j=numel(map)+1;
    assert(n+j<=24,'监视超限。已有 %d 个参数，最多可选 %d 个标量（含默认附加通道）。',n,24-n);
    field=sprintf('Watch%02d',j);
    src=[task '/' path];ports=get_param(src,'PortHandles');out=ports.Outport(k);
    sys=get_param(src,'Parent');
    while ~strcmp(sys,task)
        target=[sys '/' field];
        add_block('built-in/Outport',target);
        q=get_param(target,'PortHandles');add_line(sys,out,q.Inport);
        port=str2double(get_param(target,'Port'));
        ports=get_param(sys,'PortHandles');out=ports.Outport(port);
        sys=get_param(sys,'Parent');
    end
    cv=[task '/' field '_Single'];
    add_block('simulink/Signal Attributes/Data Type Conversion',cv,'OutDataTypeStr','single');
    ports=get_param(cv,'PortHandles');add_line(task,out,ports.Inport);
    add_block('built-in/Outport',[task '/' field],'PortDimensions','1','SignalType','real');
    add_line(task,[field '_Single/1'],[field '/1']);
    map(j)=struct('name',label,'source',rel,'port',k,'column',3+n+j,'field',field,'task',task);
    fprintf('PARAM_FRAME(%d) %s | %s\n',3+n+j,label,rel);
end
end
function mask=startsWithEach(rel,prefix)
mask=cellfun(@(p)startsWith(rel,[p '/']),prefix);
end
