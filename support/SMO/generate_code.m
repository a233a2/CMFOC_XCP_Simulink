function generate_code
folder=fileparts(mfilename('fullpath'));
cfg=CMFOC_Config('SMO');
top='CM31_M1_XCP'; ctrl='CM31_M1_SMO';
loadCtrl='CM31_M2_SMO';
assert(~bdIsLoaded(loadCtrl) && ~bdIsLoaded(top) && ~bdIsLoaded(ctrl),'请先保存并关闭 CM31 模型。');
load_system(fullfile(fullfile(fileparts(fileparts(folder)),'Examples','SMO'),[top '.slx']));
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
if ~strcmp(ctrl,loadCtrl)
    CMFOC_Gains(ctrl,cfg);
end
if strcmp(ctrl,loadCtrl)
    % M2 保留 ABZ 电流控制，移除 M1 专用启动和观测器。
    for part={'发送 ADC','读取 ADC','强拖启动','读取 Duty','电压延迟','滑模观测器与锁相环','控制采样','发送 SMO','读取 SMO','Estimate'}
        b=[ctrl '/' part{1}];
        h=get_param(b,'PortHandles');
        for port=[h.Inport h.Outport]
            ln=get_param(port,'Line');if ln~=-1,delete_line(ln);end
        end
        delete_block(b);
    end
    add_line(ctrl,'Signals/1','测量与给定/1');
    % M2 与 M1 共用双轴电流环。第六路改为带符号的 Iq 指令，不使用速度调节器。
    p=[ctrl '/速度控制环路'];
    % 保留外部端口及其连线，避免重建 Inport 时丢失输入。
    lines=find_system(p,'FindAll','on','SearchDepth',1,'Type','line');
    for h=lines(:)',if ishandle(h),delete_line(h);end,end
    blocks=find_system(p,'SearchDepth',1,'Type','Block');
    for k=2:numel(blocks)
        if ~ismember(get_param(blocks{k},'BlockType'),{'Inport','Outport'}),delete_block(blocks{k});end
    end
    add_line(p,'给定 rpm/1','Iq 参考 A/1');
    for name={'反馈 rpm','闭环许可'}
        add_block('built-in/Terminator',[p '/未使用' name{1}]);
        add_line(p,[name{1} '/1'],['未使用' name{1} '/1']);
    end
    h=get_param(p,'PortHandles');
    assert(all(get_param(h.Inport(1),'Line')~=-1) && get_param(h.Outport,'Line')~=-1);
end
end
for model={'CM31_M1_SMO',loadCtrl,top}
    m=model{1};
    slbuild(m);
    path=fullfile(folder,'build','generated',[m '_ert_rtw']);
    if strcmp(m,loadCtrl)
        srcText=fileread(fullfile(path,[m '.c']));
        assert(contains(srcText,'CM31_M2_SMO_U.Signals[5]'),'M2 转矩给定未生成');
    end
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
