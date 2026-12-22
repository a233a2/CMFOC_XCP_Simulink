function k21_offline
m='DualFOC';d=tempname(fullfile(pwd,'build'));mkdir(d);
src=fullfile(pwd,'Examples',m);
copyfile(fullfile(src,[m '.slx']),d);
s=fileread(fullfile(src,'PreRUN.m'));
s=strrep(s,'''DengFOC2208''','''Kinco200W''');
s=strrep(s,'coupled = false','coupled = true');
s=strrep(s,'cfg.LoadA = 0.05','cfg.LoadA = 0');
writelines([string(s);"cfg.KincoBench=true;cfg.KincoDrive=true;cfg.KincoNative=true;cfg.Reference=30;"],fullfile(d,'PreRUN.m'));
disp(d);
open_system(fullfile(d,[m '.slx']));
guard=onCleanup(@()close_system(m,0));
CMFOC_Project('native',m);CMFOC_Project('verify',m);
stamp=jsondecode(fileread(fullfile(d,'.cm31',m,'stamp.json')));
assert(~stamp.noDrive&&stamp.cfg.KincoNative);
CMFOC_KincoLease(m,'start');pause(.25);CMFOC_KincoLease(m,'stop');
assert(isempty(timerfindall('Tag','CM31Lease_DualFOC')));
assert(strcmp(get_param(m,'ExtModeConnected'),'off'));
disp('K21 BUILD PASS');
clear guard
dual_foc_smoke
end
