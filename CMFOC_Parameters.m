function [schema,values,cfg]=CMFOC_Parameters(folder,bind)
% 只读取当前工程脚本中的 Tune_*，不扫描其他模型的工作区。
root=fileparts(mfilename('fullpath'));
if ~any(strcmpi(strsplit(path,pathsep),root)),addpath(root);end
run(fullfile(folder,'PreRUN.m'));
names=sort(who('Tune_*'));
n=numel(names);
assert(n<=24,'每个独立模型最多支持 24 个具名快环参数。');
schema=struct;values=zeros(1,n,'single');
for i=1:n
    key=names{i};
    assert(~isempty(regexp(key,'^Tune_[A-Za-z][A-Za-z0-9_]{0,25}$','once')),'无效参数名 %s。',key);
    p=eval(key);
    assert(isa(p,'Simulink.Parameter')&&isa(p.Value,'single')&&isscalar(p.Value)&&...
        strcmp(p.CoderInfo.StorageClass,'ExportedGlobal')&&isempty(p.CoderInfo.Identifier),...
        '%s 必须是 single 标量参数，请通过 CMFOC_Param 创建。',key);
    checked=CMFOC_Param(p.Value,p.Min,p.Max);
    schema.(key)=[checked.Min;checked.Max];
    values(i)=checked.Value;
end
if bind
    previous=getappdata(0,'CM31BoundParameters');
    if ~isempty(previous)
        for k=fieldnames(previous)'
            name=k{1};
            if evalin('base',['exist(''' name ''',''var'')']) && isequal(evalin('base',name),previous.(name))
                evalin('base',['clear ' name]);
            end
        end
    end
    bound=struct;
    for i=1:n
        name=names{i};
        p=eval(name);
        if evalin('base',['exist(''' name ''',''var'')'])
            other=evalin('base',name);
            assert(isa(other,'Simulink.Parameter')&&isequal(other.Value,p.Value)&&...
                isequal(other.Min,p.Min)&&isequal(other.Max,p.Max),'基础工作区已有同名变量 %s，请先另存或清除。',name);
        end
        assignin('base',name,p);bound.(name)=p;
    end
    setappdata(0,'CM31BoundParameters',bound);
end
end
