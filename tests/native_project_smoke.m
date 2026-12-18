function native_project_smoke
% 在空目录使用实际工具条命令。不会连接真实端口或调用烧录程序。
root=fileparts(fileparts(mfilename('fullpath')));
d=tempname(fullfile(root,'build'));m='NativeDemo';
file=fullfile(d,[m '.slx']);
CMFOC_New(file);close_system(m,0);
p=fullfile(d,'PreRUN.m');
s=regexprep(fileread(p),'''COM[0-9]+''','''COM999999''');
writelines(string(strtrim(s)),p);
open_system(file);close=onCleanup(@()close_system(m,0));
actions=jsondecode(fileread(fullfile(root,'resources','json','cmfoc31Actions.json')));
found=false;
for k=1:numel(actions.entries)
    a=actions.entries{k};
    if strcmp(a.id,'cm31NativeAction')
        evalin('base',a.command);found=true;break
    end
end
assert(found && strcmp(get_param(m,'HardwareBoard'),'CMFOC31 XCP Diagnostic'));
oneclick_smoke(m);
CMFOC_Project('normal',m);
assert(strcmp(get_param(m,'SimulationMode'),'normal') && strcmp(get_param(m,'ExtModeConnected'),'off'));
r=sim(m);v=r.logsout.getElement('SIM_FRAME').Values.Data;
assert(v(end,1)==7);
disp('NATIVE BASIC RESTORE PASS');
end
