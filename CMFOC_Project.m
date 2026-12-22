function [out,schema,values]=CMFOC_Project(action,m,gcc)
% 独立模型入口。生成目录位于用户项目的 .cm31 内。
out=[];
if nargin<2,m=bdroot;end
m=char(m);root=fileparts(mfilename('fullpath'));
if strcmp(action,'config')
    [schema,values,cfg]=CMFOC_Parameters(m,nargin>2&&isequal(gcc,true));
    assert(ischar(cfg.Port)&&isrow(cfg.Port)&&~isempty(regexp(cfg.Port,'^COM[1-9][0-9]*$','once')));
    fields={'Reference','Gain','Bias','Limit'};
    if isfield(cfg,'LoadA'),fields={'Reference','LoadA','BusV'};elseif isfield(cfg,'Motor'),fields={'Reference','LoadNm','IdRef','BusV'};end
    for key=[{'Axis','Baud','FastHz','PwmHz','DeadtimeNs'} fields]
        validateattributes(cfg.(key{1}),{'double'},{'real','scalar','finite','>=',-realmax('single'),'<=',realmax('single')});
    end
    assert(ismember(cfg.Axis,[1 2])&&cfg.Baud==6000000&&ismember(cfg.PwmHz,[10000 20000])&&...
        ismember(cfg.FastHz,[10000 20000])&&cfg.FastHz<=cfg.PwmHz&&cfg.DeadtimeNs>=100&&...
        cfg.DeadtimeNs<=1500&&fix(cfg.DeadtimeNs)==cfg.DeadtimeNs,'采样轴、波特率、载波、快环或死区配置无效。');
    if isfield(cfg,'KincoNative')
        assert(islogical(cfg.KincoNative)&&isscalar(cfg.KincoNative));
        if cfg.KincoNative,assert(cfg.KincoBench && cfg.KincoDrive && cfg.Motor.Coupled);end
    end
    if isfield(cfg,'KincoBench') && cfg.KincoBench
        assert(isfield(cfg,'KincoDrive') && isfield(cfg,'LoadA') && ...
            cfg.Axis==1 && cfg.FastHz==20000 && cfg.PwmHz==20000 && cfg.DeadtimeNs==500);
    end
    if isfield(cfg,'KincoDrive')
        assert(islogical(cfg.KincoDrive)&&isscalar(cfg.KincoDrive)&&islogical(cfg.KincoBench)&&isscalar(cfg.KincoBench));
        if cfg.KincoDrive
            assert(cfg.KincoBench&&cfg.Reference==30&&cfg.LoadA==0&&cfg.Motor.Coupled,'实机初值必须是 30 rpm、0 A 对拖。');
        end
    end
    out=cfg;return
end
assert(bdIsLoaded(m)&&strcmp(get_param(m,'Tag'),'CMFOC31Project'),'请先打开独立模型。');
file=get_param(m,'FileName');folder=fileparts(file);
[cfg,schema,tunable]=CMFOC_Project('config',folder,~ismember(action,{'check','verify'}));
b=fullfile(folder,'.cm31',m);
elf=fullfile(b,[m '.elf']);
args=sprintf('0, ''%s'', %d, ''%s''',cfg.Port,cfg.Baud,strrep(strrep(elf,'\','/'),'''',''''''));
if isfield(cfg,'Motor') && ~ismember(action,{'check','verify'}),assignin('base','FOC',cfg.Motor);end
obj=get_param(m,'Object');
if isappdata(obj,'CM31Failure') && (strcmp(action,'verify') || ...
        (strcmp(action,'sync') && strcmp(get_param(m,'SimulationMode'),'external')))
    rethrow(getappdata(obj,'CM31Failure'));
end
if strcmp(action,'verify')
    assert(strcmp(get_param(m,'ExtModeConnected'),'off'),'请先断开已有 XCP 连接。');
    if contains(get_param(m,'PostCodeGenCommand'),'CMFOC_NativeBuild')
        assert(strcmp(get_param(m,'ExtModeMexArgs'),args) && ...
            strcmp(get_param(m,'HardwareConnection'),'TargetConnection-External Mode Connection'),...
            '串口或 ELF 连接信息已改变，请重新准备原生模式。');
    else
        assert(strcmp(get_param(m,'SimulationStatus'),'stopped'),'请先停止仿真。');
    end
    assert(strcmp(get_param(m,'Dirty'),'off'),'请先保存并重新准备原生工程。');
    verify(m,b,cfg,file,root,schema);return
end
if strcmp(action,'sync') && strcmp(get_param(m,'SimulationMode'),'external')
    verify(m,b,cfg,file,root,schema);return
end
assert(ismember(action,{'load','check','native','build','external','normal','sync'}),'不支持的工程操作');
wasDirty=strcmp(get_param(m,'Dirty'),'on');
if ismember(action,{'native','build','external','check'})
    assert(~wasDirty,'存在未保存的修改，请先保存模型。');
end
if strcmp(action,'load')
    CMFOC_RegisterBoard(cfg.Port,true,m);
    if isfield(cfg,'LoadA') && strcmp(get_param([m '/LoadA'],'Value'),'single(cfg.LoadA)')
        % 保留 single 输出，允许用户在运行中输入普通数字。
        set_param([m '/LoadA'],'Value','double(single(cfg.LoadA))');
    end
    CMFOC_Toolstrip;
    set_param(m,'HardwareBoard','CMFOC31');
end
if strcmp(action,'sync')
    assignin('base','cfg',cfg);
    return
end
assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && strcmp(get_param(m,'ExtModeConnected'),'off'),'请先停止并断开。');
assignin('base','cfg',cfg);
Simulink.fileGenControl('set','CacheFolder',fullfile(b,'cache'),'CodeGenFolder',fullfile(b,'generated'),...
    'CodeGenFolderStructure',Simulink.filegen.CodeGenFolderStructure.ModelSpecific,'createDir',true);
set_param(m,'ExtModeMexArgs',args);
if ~wasDirty,set_param(m,'Dirty','off');end
if strcmp(action,'check'),verify(m,b,cfg,file,root,schema);disp('PROJECT CHECK PASS | no target access');return,end
if strcmp(action,'build')
    assert(nargin==3&&isfile(fullfile(gcc,'bin','arm-none-eabi-gcc.exe')),'请提供 Arm GCC 根目录。');
end
native=strcmp(action,'native');
if native && isappdata(obj,'CM31Preparing') && isappdata(obj,'CM31LastNative')
    % 仅在当前打开的模型内复用。端口独立刷新，算法和参数必须保持匹配。
    last=getappdata(obj,'CM31LastNative');
    if isequal(tunable,last.values) && strcmp(file,last.file) && isfile(fullfile(b,'stamp.json')) && ...
            strcmp(last.digest,CMFOC_Hash(fullfile(b,'stamp.json')))
        valid=false;
        try
            verify(m,b,cfg,file,root,schema);
            valid=strcmp(CMFOC_Hash(elf),CMFOC_Hash(fullfile(b,'generated',[m '.elf'])));
        catch
            % 模型、参数或生成物有变，走完整构建。
        end
        if valid
            CMFOC_PrepareNative(m,b,cfg,args,'activate');
            if isappdata(obj,'CM31Failure'),rmappdata(obj,'CM31Failure');end
            disp('CMFOC REUSE VERIFIED NATIVE BUILD');
            return
        end
    end
end
if ismember(action,{'normal','build','external','native'}) && contains(get_param(m,'PostCodeGenCommand'),'CMFOC_NativeBuild')
    set_param(m,'SimulationMode','normal','HardwareBoard','CMFOC31','GenCodeOnly','on',...
        'PostCodeGenCommand','','Toolchain','Automatically locate an installed toolchain');
    % 统一 CMFOC31 的 XCP 传输由原生板卡定义。
    set_param(m,'ExtModeMexArgs',args);
end
external=ismember(action,{'external','build','native'});
if external && ~isappdata(obj,'CM31NormalStop')
    setappdata(obj,'CM31NormalStop',get_param(m,'StopTime'));
elseif ~external && isappdata(obj,'CM31NormalStop')
    set_param(m,'StopTime',getappdata(obj,'CM31NormalStop'));
    rmappdata(obj,'CM31NormalStop');
end
if strcmp(action,'external'),verify(m,b,cfg,file,root,schema);end
if isfield(cfg,'LoadA')
    for path={'/Snapshot','/Readback'}
        ph=get_param([m path{1}],'PortHandles');
        if external,flag='on';else,flag='off';end
        set_param(ph.Outport,'DataLogging',flag);
    end
end
if external
    set_param([m '/Offline'],'Commented','on');
    set_param(m,'FixedStep','0.001','StopTime','inf','ReturnWorkspaceOutputs','off');
else
    set_param([m '/Offline'],'Commented','off');
    set_param(m,'SimulationMode','normal','FixedStep','1/cfg.FastHz','ReturnWorkspaceOutputs','on');
end
if ismember(action,{'normal','load'}) && ~isappdata(get_param(m,'Object'),'CM31Preparing')
    CMFOC_AutoNative(m,cfg,args);
end
if strcmp(action,'external')
    stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
    if isfield(stamp,'native') && stamp.native
        CMFOC_PrepareNative(m,b,cfg,args,'activate');
    else
        set_param(m,'SimulationMode','external','Dirty','off');
    end
    return
end
if ~wasDirty,set_param(m,'Dirty','off');end
if ~native && ~strcmp(action,'build'),return,end

original=get_param(m,'InitFcn');
set_param(m,'SimulationMode','normal','InitFcn','');
cleanup=onCleanup(@()restore(m,original));
task='CM31_Task';assert(~bdIsLoaded(task));
new_system(task);closeTask=onCleanup(@()close_system(task,0));
set_param(task,'SystemTargetFile','ert.tlc','TargetLang','C','GenCodeOnly','on',...
    'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','1/cfg.FastHz',...
    'EnableMultiTasking','off','ProdHWDeviceType','ARM Compatible->ARM Cortex-M',...
    'HardwareBoard','CMFOC31','TargetOS','BareBoardExample','StopTime','inf',...
    'DefaultParameterBehavior','Inlined','SignalLogging','off','GenerateSampleERTMain','on');
addpath(fullfile(root,'tools'));
if isfield(cfg,'KincoBench') && cfg.KincoBench
    assert(native && strcmp(m,'DualFOC') && cfg.Motor.Coupled && cfg.Motor.Counts==10000 && cfg.Motor.M2.Counts==10000 && ...
        cfg.Motor.PolePairs==3 && cfg.Motor.M2.PolePairs==3 && cfg.DeadtimeNs==500);
    for axis=1:2
        assert(strcmp(get_param(sprintf('%s/M%d_Enable',m,axis),'Value'),'0'),'构建 Kinco 台架固件前先关闭两个开关。');
    end
    loadTask='CM31_Load';assert(~bdIsLoaded(loadTask));new_system(loadTask);
    closeLoad=onCleanup(@()close_system(loadTask,0));
    cs=copy(getActiveConfigSet(task));cs.Name='KincoLoad';
    attachConfigSet(loadTask,cs);setActiveConfigSet(loadTask,cs.Name);
    cm31_kinco_task(task,m,1);cm31_kinco_task(loadTask,m,2);
    models={task,loadTask};
else
    Simulink.SubSystem.copyContentsToBlockDiagram([m '/Offline/Fast'],task);
    models={task,m};if native,models={task};end
end
for name=models
    model=name{1};slbuild(model);
    dir=fullfile(b,'generated',[model '_ert_rtw']);
    info=load(fullfile(dir,'buildInfo.mat'),'buildInfo').buildInfo;
    src=replace(string(info.getSourceFiles(true,true)),'$(START_DIR)',fileparts(dir));
    inc=replace(string(info.getIncludePaths(true)),'$(START_DIR)',fileparts(dir));
    meta=struct('sources',src,'includes',inc,'defines',string(info.getDefines()));
    writelines(jsonencode(meta),fullfile(b,[model '.json']));
end
id=cm31_parameter_header(b,m,schema,cfg);
writelines(jsonencode(cfg),fullfile(b,'config.json'));
if native
    CMFOC_PrepareNative(m,b,cfg,args);
else
    old=pwd;back=onCleanup(@()cd(old));cd(root);
    keys={'CM31_ARM_ROOT','CM31_PROJECT','CM31_NAME'};
    values={char(gcc),b,m};previous=cellfun(@getenv,keys,'UniformOutput',false);
    env=onCleanup(@()setvars(keys,previous));setvars(keys,values);
    status=system('pwsh -NoProfile -Command "& ./project.ps1 -GccRoot $env:CM31_ARM_ROOT -Project $env:CM31_PROJECT -Name $env:CM31_NAME"','-echo');
    assert(status==0,'独立固件编译失败。');
end
stamp=hashes(m,b,cfg,file,root);stamp.schema=schema;stamp.id=id;stamp.native=native;
writelines(jsonencode(stamp),fullfile(b,'stamp.json'));
if native
    if isappdata(obj,'CM31Failure'),rmappdata(obj,'CM31Failure');end
    setappdata(obj,'CM31LastNative',struct('file',file,'values',tunable,...
        'digest',CMFOC_Hash(fullfile(b,'stamp.json'))));
    clear cleanup
    CMFOC_PrepareNative(m,b,cfg,args,'activate');
end
if stamp.noDrive,disp(['PROJECT BUILD PASS | NO DRIVE | ' elf]);else,disp(['KINCO DRIVE BUILD | ' elf]);end
end
function restore(m,original)
set_param(m,'InitFcn',original);
CMFOC_Project('normal',m);
set_param(m,'Dirty','off');
end
function setvars(keys,values)
for i=1:numel(keys),setenv(keys{i},values{i});end
end
function h=hashes(m,b,cfg,file,root)
h=struct('noDrive',~(isfield(cfg,'KincoDrive')&&cfg.KincoDrive),'model',CMFOC_Hash(file),'library',CMFOC_Hash(fullfile(root,'CMFOC31_lib.slx')),...
    'cfg',rmfield(cfg,'Port'),'elf',CMFOC_Hash(fullfile(b,[m '.elf'])),'hex',CMFOC_Hash(fullfile(b,[m '.hex'])));
end
function verify(m,b,cfg,file,root,schema)
stamp=fullfile(b,'stamp.json');
assert(isfile(stamp),'请先构建独立固件。');
saved=jsondecode(fileread(stamp));
if isfield(saved,'native'),saved=rmfield(saved,'native');end
if isfield(saved,'schema')
    assert(isequaln(saved.schema,schema),'参数名称或范围已修改，请重新构建。');
    saved=rmfield(saved,{'schema','id'});
else
    assert(isempty(fieldnames(schema)),'旧项目需要更新模板。');
end
assert(isequaln(saved,hashes(m,b,cfg,file,root)),...
    '模型、参数或构建产物未匹配，请保存后重新构建。');
end
