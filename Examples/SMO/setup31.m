function setup31(m)
% 从 SLX 位置定位支持包，不依赖永久 MATLAB 路径。
folder=fileparts(get_param(m,'FileName'));
addpath(fileparts(fileparts(folder)),'-begin');
CMFOC_SetupModel(m,folder);
end
