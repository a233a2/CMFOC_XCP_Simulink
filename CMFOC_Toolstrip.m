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
assert(~isempty(c) && any(strcmp({c.name},'CMFOC31')),'未找到 CMFOC 工具条。');
active=c(find(strcmp({c.name},'CMFOC31'),1)).path;
if ~strcmpi(active,root)
    % 同机解压多份支持包时，只允许复用内容完全一致的菜单。
    for name={'cmfoc31Actions.json','cmfoc31Tab.json'}
        rel=fullfile('resources','json',name{1});
        assert(isfile(fullfile(active,rel)) && ...
            isequal(jsondecode(fileread(fullfile(active,rel))),jsondecode(fileread(fullfile(root,rel)))), ...
            '其他版本的 CMFOC 工具条已加载，请重新启动 MATLAB。');
    end
end
addpath(root,'-begin');
assert(strcmpi(which('CMFOC_Action'),fullfile(root,'CMFOC_Action.m')),'工具条回调路径冲突。');
disp('CMFOC 3.1 TOOLSTRIP READY');
end
