function openocd_root_smoke
% 临时模拟工具目录，只检查解析，不运行可执行文件。
d=tempname;mkdir(d);clean=onCleanup(@()rmdir(d,'s'));
root=fullfile(d,'tool path');mkdir(fullfile(root,'bin'));
mkdir(fullfile(root,'openocd','scripts','interface'));
fclose(fopen(fullfile(root,'bin','openocd.exe'),'w'));
f=fullfile(d,'PreRUN.m');
writelines("OpenOcdRoot = 'tool path';",f);
expectInvalid(d);
fclose(fopen(fullfile(root,'openocd','scripts','interface','cmsis-dap.cfg'),'w'));
assert(strcmp(CMFOC_OpenOcdRoot(d),root));
writelines("OpenOcdRoot = '"+string(root)+"';",f);
assert(strcmp(CMFOC_OpenOcdRoot(d),root));
old=getenv('CM31_OCD_ROOT');back=onCleanup(@()setenv('CM31_OCD_ROOT',old));
setenv('CM31_OCD_ROOT',root);
writelines("OpenOcdRoot = 'wrong';",f);
expectInvalid(d);
writelines("OpenOcdRoot = '';",f);
expected=fullfile(fileparts(which('CMFOC_OpenOcdRoot')),'tools','openocd');
if ~isfolder(expected),expected=root;end
assert(strcmp(CMFOC_OpenOcdRoot(d),expected));
writelines("% legacy",f);
assert(strcmp(CMFOC_OpenOcdRoot(d),expected));
disp('OPENOCD ROOT PASS');
end
function expectInvalid(d)
try
    CMFOC_OpenOcdRoot(d);
catch err
    assert(strcmp(err.identifier,'CMFOC:InvalidOpenOCD'));return
end
error('Invalid OpenOCD accepted');
end
