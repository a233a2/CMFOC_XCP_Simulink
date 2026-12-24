function CMFOC_Uninstall
% 仅解除支持包的会话路径。保留用户工程、端口和共享 target 注册。
assert(~bdIsLoaded('CM31_M1_XCP'),'请先停止并关闭模型。');
root=fileparts(mfilename('fullpath'));
for p={fullfile(root,'tools','cm31registry'),fullfile(root,'support','ABZ'),fullfile(root,'support','SMO'),fullfile(root,'tools'),root}
    if any(strcmpi(strsplit(path,pathsep),p{1})),rmpath(p{1});end
end
clear CMFOC_Compiler
if isappdata(0,'CMFOC31Example'),rmappdata(0,'CMFOC31Example');end
disp('Session paths released. No files deleted.');
end
