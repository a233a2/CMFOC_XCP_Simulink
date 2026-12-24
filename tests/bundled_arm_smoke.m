function bundled_arm_smoke
% Run in a dedicated R2024b batch process, never on an active bench session.
assert(batchStartupOptionUsed);
root=fileparts(fileparts(mfilename('fullpath')));
addpath(root);addpath(fullfile(root,'tests'));
parts=strsplit(path,pathsep);
parts=parts(contains(parts,'SupportPackages','IgnoreCase',true));
if ~isempty(parts),rmpath(parts{:});end
RTW.TargetRegistry.getInstance('reset');
assert(~any(strcmp(coder.make.getToolchains,'GNU Tools for ARM Embedded Processors')));
old=getpref('CMFOC31','root','');had=ispref('CMFOC31','root');
cleanup=onCleanup(@()restore(had,old));
CMFOC_Install('','dual');
assert(strcmp(CMFOC_Compiler,'CMFOC Arm GCC 15.2.1'));
assert(strcmpi(CMFOC_OpenOcdRoot(fullfile(root,'Examples','DualFOC')),fullfile(root,'tools','openocd')));
d=tempname(fullfile(root,'build'));mkdir(d);
src=fullfile(root,'Examples','DualFOC');
copyfile(fullfile(src,'DualFOC.slx'),d);
s=fileread(fullfile(src,'PreRUN.m'));
s=strrep(s,'CMFOC_Port()','''COM999999''');
writelines(string(strtrim(s)),fullfile(d,'PreRUN.m'));
c=CMFOC_Project('config',d);assert(strcmp(c.Target,'Virtual')&&~c.Drive);
open_system(fullfile(d,'DualFOC.slx'));
close=onCleanup(@()close_system('DualFOC',0));
assert(strcmp(get_param('DualFOC','Toolchain'),CMFOC_Compiler));
oneclick_smoke('DualFOC');
b=fullfile(d,'.cm31','DualFOC');
f=jsondecode(fileread(fullfile(b,'stamp.json')));
assert(f.noDrive && f.native && strcmp(f.hex,CMFOC_Hash(fullfile(b,'DualFOC.hex'))));
assert(strcmp(get_param('DualFOC','SimulationMode'),'normal'));
before=getenv('PSModulePath');
start=pwd;back=onCleanup(@()cd(start));cd(root);
assert(CMFOC_WindowsShell('& ./deploy.ps1 -Example ABZ')==0);
assert(CMFOC_WindowsShell('& ./deploy.ps1 -Example SMO')==0);
assert(strcmp(before,getenv('PSModulePath')));
disp('BUNDLED DUALFOC PASS');
end
function restore(had,old)
if had,setpref('CMFOC31','root',old);elseif ispref('CMFOC31','root'),rmpref('CMFOC31','root');end
end
