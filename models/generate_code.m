function generate_code
folder=fileparts(mfilename('fullpath'));
cfg=PreRUN;
top='CM31_M1_XCP'; ctrl='CM31_M1_FOC';
assert(~bdIsLoaded(top) && ~bdIsLoaded(ctrl),'请先保存并关闭 CM31 模型。');
load_system(fullfile(folder,[top '.slx']));
cleanup=onCleanup(@() close_build(top,ctrl));
% ERT 独立生成两个调度入口。控制器仅从本文件的子系统提取，不读取其他 SLX。
set_param(top,'InitFcn','','SimulationMode','normal','GenCodeOnly','on');
set_param([top '/离线闭环'],'Commented','on');
set_param(top,'FixedStep','0.001','StopTime','inf','ReturnWorkspaceOutputs','off');
new_system(ctrl);
set_param(ctrl,'SystemTargetFile','ert.tlc','TargetLang','C', ...
    'SolverType','Fixed-step','Solver','FixedStepDiscrete','EnableMultiTasking','off', ...
    'ProdHWDeviceType','ARM Compatible->ARM Cortex-M','GenCodeOnly','on','StopTime','inf', ...
    'GenerateSampleERTMain','on','TargetOS','BareBoardExample','HardwareBoard','CMFOC31', ...
    'ZeroInternalMemoryAtStartup','on','ZeroExternalMemoryAtStartup','on', ...
    'FixedStep','0.00005','DefaultParameterBehavior','Inlined','SignalLogging','off');
Simulink.SubSystem.copyContentsToBlockDiagram([top '/离线闭环/双环 FOC'],ctrl);
for model={ctrl,top}
    m=model{1};
    slbuild(m);
    path=fullfile(folder,'build','generated',[m '_ert_rtw']);
    info=load(fullfile(path,'buildInfo.mat'),'buildInfo').buildInfo;
    src=replace(string(info.getSourceFiles(true,true)),'$(START_DIR)',fileparts(path));
    inc=replace(string(info.getIncludePaths(true)),'$(START_DIR)',fileparts(path));
    details=struct('sources',src,'includes',inc,'defines',string(info.getDefines()),'model',m,'release',version('-release'));
    writelines(jsonencode(details,'PrettyPrint',true),fullfile(folder,'build',[m '.json']));
    close_system(m,0);
end
writelines(jsonencode(cfg,'PrettyPrint',true),fullfile(folder,'build','config.json'));
end

function close_build(top,ctrl)
if bdIsLoaded(ctrl),close_system(ctrl,0);end
if bdIsLoaded(top),close_system(top,0);end
end
