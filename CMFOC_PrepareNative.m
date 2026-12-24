function CMFOC_PrepareNative(m,b,cfg,args,phase)
% 只注册当前会话。以 External Mode Connection 使用本项目的 XCP 参数。
tc=CMFOC_Compiler;
assert(~isempty(tc),'请解压含 Arm GCC 的 CMFOC 完整支持包。');
board=CMFOC_RegisterBoard(cfg.Port,true,m);
set_param(m,'HardwareBoard',board.Name);
set_param(m,'Toolchain',tc,'GenCodeOnly','off','GenerateMakefile','on',...
    'PostCodeGenCommand',sprintf('CMFOC_NativeBuild(buildInfo,''%s'');',m),...
    'HardwareConnection','TargetConnection-External Mode Connection','ExtModeMexArgs',args);
assert(strcmp(get_param(m,'ExtModeMexFile'),'ext_xcp') && strcmp(get_param(m,'ExtMode'),'on'));
if nargin==5 && strcmp(phase,'register'),return,end
if isfield(cfg,'LoadA')
    CMFOC_StatusPanel(m,cfg,true);
    CMFOC_LiveSignals(m,b);
end
if nargin==5
    assert(strcmp(phase,'activate'));
    obj=get_param(m,'Object');
    if ~isappdata(obj,'CM31NormalStop'),setappdata(obj,'CM31NormalStop',get_param(m,'StopTime'));end
    if isfield(cfg,'LoadA')
        for path={'/Snapshot','/Readback'}
            ph=get_param([m path{1}],'PortHandles');set_param(ph.Outport,'DataLogging','on');
        end
    end
    set_param([m '/Offline'],'Commented','on');
    set_param(m,'FixedStep','0.001','StopTime','inf','ReturnWorkspaceOutputs','off',...
        'SimulationMode','external','Dirty','off');
    fprintf('NATIVE READY | %s | %s | Run on Custom Hardware > Monitor & Tune\n',m,cfg.Port);
    return
end
text=sprintf(['#define CM31_BAUD 6000000\n#define AXIS_INDEX %dU\n#define CARRIER %dU\n' ...
    '#define TASK_HZ %dU\n#define DEAD_NS %dU'],cfg.Axis-1,cfg.PwmHz,cfg.FastHz,cfg.DeadtimeNs);
writelines(string(text),fullfile(b,'cm31_config.h'));
text=sprintf(['#include "%s.h"\n#define XCP_MODEL %s_M\n#define PROJECT_PARAMS %s_P\n' ...
    '#define PROJECT_INPUT %s_U\n#define OUT %s_Y\n#define PROJECT_STEP %s_step\n' ...
    '#define PROJECT_INIT %s_initialize\n#define PROJECT_END %s_terminate\n' ...
    'void project_start(void);\nvoid project_request(const float *request);'],m,m,m,m,m,m,m,m);
writelines(string(text),fullfile(b,'project_model.h'));
slbuild(m,'ForceTopModelBuild',true);
if strcmp(tc,'CMFOC Arm GCC 15.2.1')
    objcopy=fullfile(fileparts(mfilename('fullpath')),'tools','arm-gcc','bin','arm-none-eabi-objcopy.exe');
    out=fullfile(b,'generated',m);
    assert(system(sprintf('"%s" -O ihex "%s.elf" "%s.hex"',objcopy,out,out))==0,'生成 HEX 失败。');
end
for suffix={'.elf','.hex'}
    name=[m suffix{1}];
    copyfile(fullfile(b,'generated',name),fullfile(b,name));
end
end
