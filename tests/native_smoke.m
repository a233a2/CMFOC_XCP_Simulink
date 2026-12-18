function native_smoke(m)
% 仅构造 R2024b 原生目标描述，并验证预检与错误路径。不会触发 startApplication。
[board,c]=CMFOC_Native('COM10');
assert(board.IsValid&&c.IsValid&&c.CommunicationChannel.BaudRate==6000000);
assert(isa(board.Tools.ExecutionTools,'target.ExecutionService'));
assert(isa(board.CommunicationProtocolStacks,'target.ExternalMode'));
api=board.Tools.ExecutionTools.APIImplementation;
assert(strcmp(api.BuildDependencies.Classes{1},'CMFOC_ExecutionTool'));
e=CMFOC_ExecutionTool;
assert(e.getApplicationStatus()==target.ApplicationStatus.Unknown);
folder=fileparts(get_param(m,'FileName'));
e.Application=fullfile(folder,[m '.elf']);
blocked=false;
try,e.loadApplication();catch,blocked=true;end
assert(blocked);
e.Application=fullfile(folder,'.cm31',m,[m '.elf']);
assert(~e.loadApplication());
CMFOC_Monitor(m,'check');
assert(strcmp(get_param(m,'ExtModeConnected'),'off')&&strcmp(get_param(m,'SimulationMode'),'external'));
CMFOC_Project('normal',m);
disp('NATIVE DESCRIPTORS AND OFFLINE PREFLIGHT PASS');
end
