function CMFOC_Install(port,scope)
% 一次配置两个例程并生成主机信息，无设备访问。
assert(ispc&&strcmp(version('-release'),'2024b'),'请使用 Windows MATLAB R2024b。');
assert(~bdIsLoaded('CM31_M1_XCP'),'请先关闭模型。');
for feature=["Simulink","MATLAB_Coder","Real-Time_Workshop","RTW_Embedded_Coder"]
    assert(license('test',char(feature)),'缺少许可 %s。',feature);
end
if nargin<2,scope='all';end
scope=validatestring(scope,{'dual','all'});
if nargin && ~isempty(port),CMFOC_Port(port);end
CMFOC_Toolstrip;
fprintf('Compiler | %s\n',CMFOC_Compiler);
root=fileparts(mfilename('fullpath'));
if isfolder(fullfile(root,'tools','openocd'))
    fprintf('OpenOCD | %s\n',CMFOC_OpenOcdRoot(fullfile(root,'Examples','DualFOC')));
end
if strcmp(scope,'dual')
    setpref('CMFOC31','root',root);
    CMFOC_Project('config',fullfile(root,'Examples','DualFOC'));
    disp('INSTALL PASS | CMFOC31 | DualFOC | host only');
    return
end
for name=["ABZ","SMO"]
    folder=CMFOC_Select(name);
    CMFOC_Check(folder,false);
    validate_normal;
    generate_code;
    CMFOC_Check(folder,true);
    fprintf('READY %s\n',name);
end
CMFOC_Select('ABZ');
setpref('CMFOC31','root',fileparts(mfilename('fullpath')));
fprintf('INSTALL PASS | CMFOC31 | ABZ + SMO | host only\n');
end
