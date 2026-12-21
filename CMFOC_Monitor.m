function CMFOC_Monitor(m,mode)
% 独立诊断工程。只在用户确认后发起连接，绝不自动下载。
if nargin==1,mode='connect';end
assert(ismember(mode,{'check','connect'}));
assert(strcmp(get_param(m,'Tag'),'CMFOC31Project'),'仅适用于独立工程。');
CMFOC_Project('external',m);
folder=fileparts(get_param(m,'FileName'));
cfg=CMFOC_Project('config',folder);
stamp=jsondecode(fileread(fullfile(folder,'.cm31',m,'stamp.json')));
assert(stamp.noDrive,'实机镜像使用专用台架流程。');
if strcmp(mode,'check'),return,end
msg=sprintf(['连接 %s，运行 %s。请确认板上已下载该工程的禁止驱动固件。\n' ...
    '如果不确定，请取消并先使用「构建并下载」。'],cfg.Port,m);
if ~strcmp(questdlg(msg,'CMFOC 3.1','连接','取消','取消'),'连接'),return,end
try
    set_param(m,'SimulationCommand','connect');
    timer=tic;
    while strcmp(get_param(m,'ExtModeConnected'),'off')&&toc(timer)<12,pause(.1);end
    assert(strcmp(get_param(m,'ExtModeConnected'),'on'),'XCP 连接超时。');
    set_param(m,'SimulationCommand','start');
    timer=tic;
    while ~strcmp(get_param(m,'ExtModeTargetSimStatus'),'running')&&toc(timer)<10,pause(.1);end
    assert(strcmp(get_param(m,'ExtModeTargetSimStatus'),'running')&&strcmp(get_param(m,'ExtModeConnected'),'on'),...
        '外部模式启动失败。');
catch failure
    if strcmp(get_param(m,'ExtModeConnected'),'on')
        try
            set_param(m,'SimulationCommand','stop');
        catch
            warning('停止请求失败，请手动断开。');
        end
    end
    rethrow(failure)
end
end
