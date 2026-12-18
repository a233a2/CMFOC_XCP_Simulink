function direct_native_smoke
% 从干净目录新建并重开。只使用两个无效测试端口，自动拒绝烧录。
root=fileparts(fileparts(mfilename('fullpath')));
d=tempname(fullfile(root,'build'));m='DirectLab';
file=fullfile(d,[m '.slx']);p=fullfile(d,'PreRUN.m');
CMFOC_New(file);
assert(strcmp(get_param(m,'SimulationMode'),'normal'));
close_system(m,0);
s=regexprep(fileread(p),'''COM[0-9]+''','''COM999998''');
writelines(string(strtrim(s)),p);
open_system(file);close=onCleanup(@()close_system(m,0));
assert(strcmp(get_param(m,'SimulationMode'),'normal') && strcmp(get_param(m,'Dirty'),'off'));
assert(contains(get_param(m,'ExtModeMexArgs'),'COM999998'));
stamp=fullfile(d,'.cm31',m,'stamp.json');
r=sim(m);v=r.logsout.getElement('SIM_FRAME').Values.Data;
assert(v(end,1)==7 && ~isfile(stamp),'Normal 不应触发固件构建。');
s=strrep(s,'COM999998','COM999999');
writelines(string(strtrim(s)),p);
oneclick_smoke(m);
assert(strcmp(get_param(m,'SimulationMode'),'normal') && isfile(stamp));
assert(contains(get_param(m,'ExtModeMexArgs'),'COM999999'));
first=dir(stamp);
oneclick_smoke(m);
second=dir(stamp);
assert(first.datenum==second.datenum && strcmp(get_param(m,'SimulationMode'),'normal'));
r=sim(m);v=r.logsout.getElement('SIM_FRAME').Values.Data;
assert(v(end,1)==7);
disp('DIRECT NATIVE PASS | load, Normal, changed COM, two cancellations and reuse');
end
