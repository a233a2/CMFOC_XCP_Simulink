function CMFOC_Build(gccRoot)
% MATLAB 内生成双算法固件。不访问串口或调试器。
if nargin<1
    gccRoot=fullfile(fileparts(mfilename('fullpath')),'tools','arm-gcc');
    if ~isfolder(gccRoot),gccRoot=fullfile(getenv('USERPROFILE'),'.eide','tools','gcc_arm');end
end
gccRoot=char(gccRoot);
assert(isfile(fullfile(gccRoot,'bin','arm-none-eabi-gcc.exe')),'请指定 Arm GCC 根目录。');
assert(~bdIsLoaded('CM31_M1_XCP'),'请保存并关闭 CM31_M1_XCP。');
root=fileparts(mfilename('fullpath'));
old=pwd;cleanup=onCleanup(@()cd(old));cd(root);
for name=["ABZ","SMO"]
    CMFOC_Select(name);
    generate_code;
end
oldRoot=getenv('CM31_ARM_ROOT');
restore=onCleanup(@()setenv('CM31_ARM_ROOT',oldRoot));
setenv('CM31_ARM_ROOT',gccRoot);
status=system('"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "& ./build.ps1 -ReuseCode -GccRoot $env:CM31_ARM_ROOT"','-echo');
assert(status==0,'构建失败，请检查 Windows PowerShell、工具链与生成日志。');
for name=["ABZ","SMO"]
    CMFOC_Check(CMFOC_Select(name),true);
end
disp('BUILD PASS | build/firmware | no flash');
end
