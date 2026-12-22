function pi_smoke(src)
d=tempname(fullfile(pwd,'build'));mkdir(d);
if nargin<1,src=fullfile(pwd,'Examples','DualFOC');end
m='PiLab';
file=fullfile(d,[m '.slx']);copyfile(fullfile(src,'DualFOC.slx'),file);
s=fileread(fullfile(src,'PreRUN.m'));
writelines([string(s);"cfg.Target='ABZDrive';cfg.Reference=30;cfg.LoadA=0;cfg.PiPercent=5;"],fullfile(d,'PreRUN.m'));
[cfg,schema,values]=CMFOC_Project('config',d);
open_system(file);guard=onCleanup(@()close_system(m,0));
CMFOC_Project('native',m);CMFOC_Project('verify',m);
b=fullfile(d,'.cm31',m);
assert(contains(fileread(fullfile(b,'cm31_params.h')),'CM31_PI_PERCENT 5'));
CMFOC_AxisLease(m,'start');clean=onCleanup(@()CMFOC_AxisLease(m,'stop'));
t=timerfindall('Tag',['CM31Lease_' m]);state=t.UserData;
assert(isequal(state.initial,values) && numel(values)==10);
state=CMFOC_StagePI(state,cfg,schema,values*single(1.04));
t.UserData=state;
assert(isequal(t.UserData.values,values*single(1.04)));
for k=1:4
    request=state.values;test=cfg;
    switch k
        case 1,request=request*single(1.04);
        case 2,test.PiPercent=0;
        case 3,test.Motor.PolePairs=5;
        case 4,request(end)=single(NaN);
    end
    blocked=false;
    try,CMFOC_StagePI(state,test,schema,request);catch,blocked=true;end
    assert(blocked && isequal(t.UserData,state));
end
clear clean
assert(isempty(timerfindall('Tag',['CM31Lease_' m])));
disp('PI HOST AND ARM PASS')
end
