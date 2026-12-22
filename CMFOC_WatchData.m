function extra=CMFOC_WatchData(run,b)
% 按本次编译的参数表编号解释向量。旧记录与当前表不同则保留原始向量。
extra={};
if isempty(b)||~isfile(fullfile(b,'schema.json'))||~isfile(fullfile(b,'stamp.json')),return,end
file=fullfile(b,'schema.json');
schema=jsondecode(fileread(file));stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
if ~isfield(schema,'watch')||isempty(schema.watch),return,end
digest=CMFOC_Hash(file);
if stamp.id~=1+mod(hex2dec(digest(1:6)),16777215),return,end
cols=cell(1,27);
for k=1:run.SignalCount
    sig=run.getSignalByIndex(k);name=sig.Name;
    if ~startsWith(name,'PARAM_FRAME'),continue,end
    v=sig.Values;if ~isa(v,'timeseries'),continue,end
    if strcmp(name,'PARAM_FRAME')
        x=squeeze(v.Data);if size(x,1)~=numel(v.Time),x=x.';end
        if size(x,2)~=27,continue,end
        for j=1:27,cols{j}=timeseries(x(:,j),v.Time);end
    else
        token=regexp(name,'^PARAM_FRAME\((\d+)(,1)?\)$','tokens','once');
        if isempty(token),continue,end
        j=str2double(token{1});if j>=1 && j<=27,cols{j}=v;end
    end
end
if isempty(cols{2}),return,end
id=double(cols{2}.Data(:));
if ~any(id==stamp.id)||any(id~=0 & id~=stamp.id)
    warning('CMFOC:WatchMap','板端记录与当前监视表不同，跳过自选信号。');return
end
for w=reshape(schema.watch,1,[])
    v=cols{w.column};
    if isempty(v)||~isequal(v.Time,cols{2}.Time),continue,end
    x=double(v.Data(:));x(id==0)=NaN;
    extra{end+1}=timeseries(x,v.Time,'Name',w.name); %#ok<AGROW>
end
end
