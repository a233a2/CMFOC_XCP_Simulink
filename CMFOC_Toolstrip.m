function CMFOC_Toolstrip
% 按会话注册，不修改 startup.m、pathdef 或其他工程的工具条。
root=fileparts(mfilename('fullpath'));
addpath(root,'-begin');
start_simulink;
c=slLoadedToolstripComponents;
if isempty(c)||~any(strcmp({c.name},'CMFOC31'))
    slCreateToolstripComponent('CMFOC31',Location=root,Persist=false);
end
slReloadToolstripConfig;
c=slLoadedToolstripComponents;
assert(~isempty(c) && any(strcmp({c.name},'CMFOC31') & strcmpi({c.path},root)), ...
    '工具条未加载，请确认 MATLAB 路径仅包含一份 CMFOC 支持包。');
disp('CMFOC 3.1 TOOLSTRIP READY');
end
