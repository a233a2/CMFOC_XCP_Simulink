function axis_config_smoke
d=tempname(fullfile(pwd,'build'));mkdir(d);
src=fullfile(pwd,'Examples','DualFOC');m='AxesLab';
file=fullfile(d,[m '.slx']);copyfile(fullfile(src,'DualFOC.slx'),file);
s=fileread(fullfile(src,'PreRUN.m'));
writelines([string(s);"cfg.Target='ABZDrive';cfg.Reference=20;cfg.LoadA=0;";...
"cfg.Start.SingleRpm=20;cfg.Start.AlignA=.3;cfg.Motor.M2.Counts=8192;cfg.Motor.M2.PolePairs=5;"],fullfile(d,'PreRUN.m'));
cfg=CMFOC_Project('config',d);
assert(cfg.Drive && ~cfg.Motor.Coupled);
bad=cfg;bad.Start.TripA=10;
rejected=false;try,CMFOC_AxisConfig(bad);catch,rejected=true;end;assert(rejected);
open_system(file);guard=onCleanup(@()close_system(m,0));
CMFOC_Project('native',m);CMFOC_Project('verify',m);
h=fileread(fullfile(d,'.cm31',m,'axis_config.h'));
disp(h);assert(all(contains(string(splitlines(h)), 'define') | strlength(string(splitlines(h)))==0 | contains(string(splitlines(h)),'pragma')));
for a=["CPR 4096","CPR2 8192","PP 7","PP2 5","PAIR_ALLOWED 0"],assert(contains(h,a));end
disp('GENERIC ABZ BUILD PASS');
end
