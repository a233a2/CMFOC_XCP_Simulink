function rtwTargetInfo(registry)
registry.registerTargetInfo(@entry);
end
function item=entry
item=coder.make.ToolchainInfoRegistry.empty;
file=fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))),'local','cm31gcc.mat');
if ~isfile(file),return,end
item=coder.make.ToolchainInfoRegistry;
item.Name='CMFOC Arm GCC 15.2.1';
item.Alias='CM31_GCC_152_WIN64';
item.FileName=file;
item.TargetHWDeviceType={'ARM Compatible->ARM Cortex-M'};
item.Platform={'win64'};
end
