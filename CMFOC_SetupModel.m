function CMFOC_SetupModel(m,root)
[~,profile]=fileparts(root);
CMFOC_Select(profile,true);
cfg=CMFOC_Config(profile);
assignin('base','FOC',rmfield(cfg,'Port'));
helpers=fullfile(fileparts(fileparts(root)),'support',profile);
if isempty(target.get('Board','CMFOC31'))
    processor=target.get('Processor','ARM Compatible-ARM Cortex-M');
    target.add(target.create('Board','Name','CMFOC31','Processors',processor),'SuppressOutput',true);
end
% 单独记录 M1_FRAME 与十个 Scope，避免重复上传根输出和七个命令。
set_param(m,'HardwareBoard','CMFOC31','SaveOutput','off');
Simulink.fileGenControl('set','CacheFolder',fullfile(helpers,'build','cache'), ...
 'CodeGenFolderStructure',Simulink.filegen.CodeGenFolderStructure.ModelSpecific, ...
 'CodeGenFolder',fullfile(helpers,'build','generated'),'createDir',true);
if strcmp(m,'CM31_M1_XCP')
    CMFOC_Serial(m,cfg);
    set_param(m,'SimulationMode','external','ExtModeArmWhenConnect','on', ...
     'ExtModeLogAll','on','ExtModeTrigMode','normal','ExtModeSendContiguousSamples','off','ReturnWorkspaceOutputs','off');
    set_param([m '/离线闭环'],'Commented','on');
    set_param(m,'FixedStep','0.001','StopTime','inf');
    set_param([m '/AS Port'],'Value','0');
    set_param([m '/LED2'],'Value','0');
    set_param([m '/Profile'],'Value','[0 0 0]');
    set_param([m '/Mode'],'Value','0');
    set_param([m '/Load A'],'Value','0');
    set_param([m '/Lease'],'Value','0');
end
end
