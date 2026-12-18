function parameter_smoke(src)
% 仅在拷贝上改 PreRUN，保留源模型和固件。
root=fileparts(fileparts(mfilename('fullpath')));
m='MotorLab';assert(~bdIsLoaded(m));
folder=tempname(fullfile(root,'build'));mkdir(folder);
for name={'MotorLab.slx','PreRUN.m'}
    copyfile(fullfile(src,name{1}),folder);
end
b=fullfile(folder,'.cm31',m);mkdir(b);
for name={'MotorLab.elf','MotorLab.hex','stamp.json'}
    copyfile(fullfile(src,'.cm31',m,name{1}),b);
end
file=fullfile(folder,[m '.slx']);script=fullfile(folder,'PreRUN.m');
orig=fileread(script);
open_system(file);closeMe=onCleanup(@()close_system(m,0));
CMFOC_Project('check',m);
r=sim(m);a=r.logsout.getElement('SIM_FRAME').Values.Data;
assert(abs(a(end,4)-60)<0.1);
edit=strrep(orig,'CMFOC_Param(0.014,','CMFOC_Param(0.008,');
assert(~strcmp(edit,orig));
writelines(string(strtrim(edit)),script);
CMFOC_Project('check',m);
r=sim(m);v=r.logsout.getElement('SIM_FRAME').Values.Data;
assert(abs(v(end,4)-60)<0.1 && max(abs(v(:,4)-a(:,4)))>1);
fprintf('PRERUN VALUE PASS | peak difference %.3f rpm\n',max(abs(v(:,4)-a(:,4))));
for s={strrep(edit,'Tune_SpeedKp','Tune_NewKp'),strrep(edit,'0.008,0,0.02','0.008,0,0.03'),strrep(edit,'0.008,0,0.02','0.08,0,0.02')}
    writelines(string(strtrim(s{1})),script);
    blocked=false;
    try,CMFOC_Project('check',m);catch err
        blocked=contains(err.message,'名称或范围')||contains(err.message,'超出范围');
    end
    assert(blocked);
end
disp('PARAMETER SCHEMA GUARD PASS')
end
