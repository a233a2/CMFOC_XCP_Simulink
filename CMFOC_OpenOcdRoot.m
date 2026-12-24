function folder=CMFOC_OpenOcdRoot(project)
% 仅下载时解析主机工具。不会把主机路径写入目标参数或固件摘要。
root=fileparts(mfilename('fullpath'));
if ~any(strcmpi(strsplit(path,pathsep),root)),addpath(root);end
requested=readTool(project);
assert((ischar(requested)&&(isempty(requested)||isrow(requested))) || ...
    (isstring(requested)&&isscalar(requested)&&~ismissing(requested)), ...
    'PreRUN.m 中 OpenOcdRoot 应为目录字符串。');
requested=strtrim(char(requested));
if ~isempty(requested)
    folder=requested;
    if isempty(regexp(folder,'^([a-zA-Z]:[\\/]|[\\/])','once'))
        folder=fullfile(project,folder);
    end
    assert(valid(folder),'CMFOC:InvalidOpenOCD',...
        '请修正 PreRUN.m 的 OpenOcdRoot，目录应含 bin/openocd.exe 和 openocd/scripts/interface/cmsis-dap.cfg。当前为 %s',folder);
    return
end
folder=fullfile(root,'tools','openocd');
if isfolder(folder)
    assert(valid(folder)&&isfile(fullfile(folder,'bin','libusb-1.0.dll'))&&...
        isfile(fullfile(folder,'bin','libftdi1.dll')),'CMFOC:IncompleteBundle',...
        '内置 OpenOCD 不完整，请重新解压完整支持包。');
    return
end
choices={getenv('CM31_OCD_ROOT'),getpref('CMFOC31','openocd',''),...
    fullfile(root,'.tools','openocd'),...
    fullfile(fileparts(fileparts(root)),'CMFOC3.1','CMFOC3_Progrem','.tools','openocd')};
for i=1:numel(choices)
    folder=choices{i};
    if valid(folder),return,end
end
error('CMFOC:MissingOpenOCD','未找到 OpenOCD。请在同目录 PreRUN.m 设置 OpenOcdRoot，例如 ''D:\Tools\openocd''，保存后重试。');
end
function yes=valid(d)
yes=~isempty(d)&&isfile(fullfile(d,'bin','openocd.exe'))&&...
    isfile(fullfile(d,'openocd','scripts','interface','cmsis-dap.cfg'));
end
function value=readTool(project)
cm31ReadOnly=true; %#ok<NASGU>
OpenOcdRoot='';
run(fullfile(project,'PreRUN.m'));
value=OpenOcdRoot;
end
