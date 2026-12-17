function CMFOC_Action(action)
% Simulink 工具条入口。Build 永不接触调试器，Deploy 另行确认。
root=fileparts(mfilename('fullpath'));
if strcmp(action,'New'),CMFOC_New;return,end
if ~ismember(action,{'Library','ABZ','SMO'}) && ~isempty(gcs) && ...
        strcmp(get_param(bdroot,'Tag'),'CMFOC31Project')
    independent(action,bdroot,root);return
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
    ocd=toolFolder('openocd','openocd.exe','选择 OpenOCD 根目录');
    if isempty(ocd),return,end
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
    status=system(['pwsh -NoProfile -Command "& ./deploy.ps1 -Example ' profile ...
        ' -Flash -OpenOcdRoot $env:CM31_OCD_ROOT"'],'-echo');
    assert(status==0,'下载失败，请查看 OpenOCD 日志。');
    disp('CMFOC 3.1 下载完成，未连接 XCP。');
end
end

function folder=toolFolder(key,exe,title)
folder=getpref('CMFOC31',key,'');
if isempty(folder)||~isfile(fullfile(folder,'bin',exe))
    folder=uigetdir(pwd,title);
    if isequal(folder,0),folder='';return,end
    assert(isfile(fullfile(folder,'bin',exe)),'目录中缺少 bin/%s。',exe);
    setpref('CMFOC31',key,folder);
end
end

function independent(action,m,root)
folder=fileparts(get_param(m,'FileName'));
switch action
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
        ocd=toolFolder('openocd','openocd.exe','选择 OpenOCD 根目录');
        if isempty(ocd),return,end
        b=fullfile(folder,'.cm31',m);
        hex=fullfile(b,[m '.hex']);
        digest=CMFOC_Hash(hex);
        msg=sprintf('覆盖目标并复位，写入禁止驱动版 %s。请确认已停稳、输出已关闭且仅连接一块目标。\n%s',m,digest);
        if ~strcmp(questdlg(msg,'CMFOC 3.1','烧录','取消','取消'),'烧录'),return,end
        CMFOC_Project('check',m);
        old=pwd;back=onCleanup(@()cd(old));cd(root);
        keys={'CM31_OCD_ROOT','CM31_HEX','CM31_SHA'};
        prev=cellfun(@getenv,keys,'UniformOutput',false);
        restore=onCleanup(@()restoreEnv(keys,prev));
        restoreEnv(keys,{ocd,hex,digest});
        status=system('pwsh -NoProfile -Command "& ./tools/flash_project.ps1 -OpenOcdRoot $env:CM31_OCD_ROOT -Hex $env:CM31_HEX -Expected $env:CM31_SHA"','-echo');
        assert(status==0,'下载失败。');
    otherwise
        error('不支持此工程操作。');
end
end
function restoreEnv(keys,values)
for i=1:numel(keys),setenv(keys{i},values{i});end
end
