function generate_code
folder=fileparts(mfilename('fullpath'));
cfg=PreRUN;
top='CM31_M1_XCP'; ctrl='CM31_M1_FOC';
loadCtrl='CM31_M2_FOC';
assert(~bdIsLoaded(loadCtrl) && ~bdIsLoaded(top) && ~bdIsLoaded(ctrl),'请先保存并关闭 CM31 模型。');
load_system(fullfile(folder,[top '.slx']));
cleanup=onCleanup(@() close_build(top,ctrl));
% ERT 独立生成两个调度入口。控制器仅从本文件的子系统提取，不读取其他 SLX。
set_param(top,'InitFcn','','SimulationMode','normal','GenCodeOnly','on');
set_param([top '/离线闭环'],'Commented','on');
set_param(top,'FixedStep','0.001','StopTime','inf','ReturnWorkspaceOutputs','off');
loadCleanup=onCleanup(@() close_build(loadCtrl,loadCtrl));
for controller={ctrl,loadCtrl}
ctrl=controller{1};
new_system(ctrl);
set_param(ctrl,'SystemTargetFile','ert.tlc','TargetLang','C', ...
    'SolverType','Fixed-step','Solver','FixedStepDiscrete','EnableMultiTasking','off', ...
    'ProdHWDeviceType','ARM Compatible->ARM Cortex-M','GenCodeOnly','on','StopTime','inf', ...
    'GenerateSampleERTMain','on','TargetOS','BareBoardExample','HardwareBoard','CMFOC31', ...
    'ZeroInternalMemoryAtStartup','on','ZeroExternalMemoryAtStartup','on', ...
    'FixedStep','0.00005','DefaultParameterBehavior','Inlined','SignalLogging','off');
Simulink.SubSystem.copyContentsToBlockDiagram([top '/离线闭环/双环 FOC'],ctrl);
if strcmp(ctrl,loadCtrl)
    % M2 与 M1 共用双轴电流环。第六路改为带符号的 Iq 指令，不使用速度调节器。
    p=[ctrl '/速度控制环路'];
    Simulink.SubSystem.deleteContents(p);
    for k=1:3
        add_block('built-in/Inport',[p '/u' num2str(k)],'Port',num2str(k));
        if k>1
            add_block('built-in/Terminator',[p '/t' num2str(k)]);
            add_line(p,['u' num2str(k) '/1'],['t' num2str(k) '/1']);
        end
    end
    add_block('built-in/Outport',[p '/Iq']);
    add_line(p,'u1/1','Iq/1');
end
end
for model={'CM31_M1_FOC',loadCtrl,top}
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
