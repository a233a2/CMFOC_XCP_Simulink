function CMFOC_Action(action)
% Simulink 工具条入口。Build 永不接触调试器，Deploy 另行确认。
root=fileparts(mfilename('fullpath'));
if strcmp(action,'New'),CMFOC_New;return,end
if ismember(action,{'NewFOC','NewDeng'}),CMFOC_New([],'dual');return,end
if strcmp(action,'Monitor'),CMFOC_Monitor(bdroot);return,end
if ~ismember(action,{'Library','ABZ','SMO'}) && ~isempty(gcs) && ...
        strcmp(get_param(bdroot,'Tag'),'CMFOC31Project')
    independent(action,bdroot);return
end
m='CM31_M1_XCP';
switch action
    case {'ABZ','SMO'}
        CMFOC_Open(action);return
    case 'Library'
        open_system(fullfile(root,'CMFOC31_lib.slx'));return
    case 'Config'
        assert(bdIsLoaded(m),'请先打开 ABZ 或 SMO 例程。');
        folder=fileparts(get_param(m,'FileName'));
        [~,name]=fileparts(folder);
        assert(strcmpi(folder,fullfile(root,'Examples',name)));
        edit(fullfile(folder,'PreRUN.m'));return
    case 'Check'
        CMFOC_Status;return
    case {'Normal','External','Build','Deploy'}
        assert(bdIsLoaded(m),'请先打开本包 ABZ 或 SMO 例程。');
    otherwise
        error('未知 CMFOC 操作。');
end
folder=fileparts(get_param(m,'FileName'));
[~,profile]=fileparts(folder);
assert(ismember(string(profile),["SMO","ABZ"]) && ...
    strcmpi(folder,fullfile(root,'Examples',profile)),'当前模型来自其他目录。');
assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && ...
    strcmp(get_param(m,'ExtModeConnected'),'off'),'请先停止并断开。');
if ismember(string(action),["Normal","External"])
    if strcmp(action,'External'),CMFOC_Check(folder,true);end
    cm31_mode(lower(action));return
end
assert(strcmp(get_param(m,'Dirty'),'off'),'请先保存算法修改。若只改过临时命令，请关闭且不保存，再重新打开。');
gcc=toolFolder('gcc','arm-none-eabi-gcc.exe','选择 Arm GCC 根目录');
if isempty(gcc),return,end
if strcmp(action,'Deploy')
    ocd=CMFOC_OpenOcdRoot(folder);
end
CMFOC_Select(profile);
CMFOC_Build(gcc);
CMFOC_Open(profile);
if strcmp(action,'Deploy')
    msg=sprintf(['即将写入可驱动版并复位，替换现有固件。请确认仅连接目标调试器、两轴已停稳、输出已关闭且现场具备断电条件。\n%s'],...
        CMFOC_Hash(fullfile(root,'build','firmware',[m '.hex'])));
    if ~strcmp(questdlg(msg,'CMFOC 3.1','烧录','取消','取消'),'烧录'),return,end
    CMFOC_Check(folder,true);
    old=pwd;back=onCleanup(@()cd(old));cd(root);
    prev=getenv('CM31_OCD_ROOT');
    restore=onCleanup(@()setenv('CM31_OCD_ROOT',prev));
    setenv('CM31_OCD_ROOT',ocd);
    status=system(['"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "& ./deploy.ps1 -Example ' profile ...
        ' -Flash -OpenOcdRoot $env:CM31_OCD_ROOT"'],'-echo');
    assert(status==0,'下载失败，请查看 OpenOCD 日志。');
    disp('CMFOC 3.1 下载完成，未连接 XCP。');
end
end

function folder=toolFolder(key,exe,title)
folder=fullfile(fileparts(mfilename('fullpath')),'tools','arm-gcc');
if strcmp(key,'gcc')&&isfile(fullfile(folder,'bin',exe)),return,end
folder=getpref('CMFOC31',key,'');
if isempty(folder)||~isfile(fullfile(folder,'bin',exe))
    folder=uigetdir(pwd,title);
    if isequal(folder,0),folder='';return,end
    assert(isfile(fullfile(folder,'bin',exe)),'目录中缺少 bin/%s。',exe);
    setpref('CMFOC31',key,folder);
end
end

function independent(action,m)
folder=fileparts(get_param(m,'FileName'));
switch action
    case 'Native'
        CMFOC_Project('native',m);
    case 'Config'
        edit(fullfile(folder,'PreRUN.m'));
    case {'Normal','External','Check'}
        CMFOC_Project(lower(action),m);
    case {'Build','Deploy'}
        assert(strcmp(get_param(m,'Dirty'),'off'),'请先保存当前工程。');
        gcc=toolFolder('gcc','arm-none-eabi-gcc.exe','选择 Arm GCC 根目录');
        if isempty(gcc),return,end
        CMFOC_Project('build',m,gcc);
        if strcmp(action,'Build'),return,end
        CMFOC_Download(m);
    otherwise
        error('不支持此工程操作。');
end
end
