function folder=CMFOC_Select(profile,loading)
% 选择工作区，不连接硬件。仅允许一套同名 SLX 活动。
if nargin<2, loading=false; end
root=fileparts(mfilename('fullpath'));
profile=upper(char(profile));
assert(isrow(profile)&&ismember(string(profile),["ABZ","SMO"]),'仅支持 ABZ 或 SMO。');
folder=fullfile(root,'Examples',profile);
m='CM31_M1_XCP';
if bdIsLoaded(m)
    actual=get_param(m,'FileName');
    if loading
        assert(strcmpi(actual,fullfile(folder,[m '.slx'])),'模型来自另一目录。');
    else
        assert(any(strcmpi(actual,{fullfile(root,'Examples','ABZ',[m '.slx']), ...
            fullfile(root,'Examples','SMO',[m '.slx'])})),'请先关闭其他工程的同名模型。');
        assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && ...
            strcmp(get_param(m,'ExtModeConnected'),'off') && strcmp(get_param(m,'Dirty'),'off'), ...
            '请停止、断开并保存模型，再切换。');
        close_system(m,0);
    end
end
for item=["ABZ","SMO"]
    old=fullfile(root,'support',char(item));
    if ~strcmpi(char(item),profile)&&any(strcmpi(strsplit(path,pathsep),old)),rmpath(old);end
end
if ~loading && any(strcmpi(pwd,{fullfile(root,'Examples','ABZ'),fullfile(root,'Examples','SMO')})) && ~strcmpi(pwd,folder)
    cd(folder);
end
helpers=fullfile(root,'support',profile);
addpath(root,helpers,fullfile(root,'tools'),'-begin');
assert(strcmpi(which('validate_link'),fullfile(helpers,'validate_link.m')), ...
    '路径冲突。请将当前文件夹切换到支持包根目录，关闭同名旧工程。');
if loading
    c=slLoadedToolstripComponents;
    if isempty(c)||~any(strcmp({c.name},'CMFOC31') & strcmpi({c.path},root))
        CMFOC_Toolstrip;
    end
end
setappdata(0,'CMFOC31Example',profile);
if ~loading
    clear check_speed_steps make_models validate_link validate_normal generate_code cm31_mode validate_fast
    cfg=CMFOC_Config(profile);
    assignin('base','FOC',rmfield(cfg,'Port'));
    fprintf('CMFOC31 | %s | %s | %d baud\n',profile,cfg.Port,cfg.Baud);
end
end
