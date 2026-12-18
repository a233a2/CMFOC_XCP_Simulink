function rows=as5600_bench(ports,duration)
% 需要先确认板上为配套禁止驱动版。本函数不刷写，执行一次外部模式静止采集。
m='CM31_M1_XCP';
assert(bdIsLoaded(m) && strcmp(get_param(m,'SimulationMode'),'external'));
assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && strcmp(get_param(m,'ExtModeConnected'),'off'));
assert(strcmpi(get_param(m,'FileName'),fullfile(fileparts(fileparts(mfilename('fullpath'))),'Examples','ABZ',[m '.slx'])));
kit=CMFOC_Check(fileparts(get_param(m,'FileName')),true);
assert(kit.noDrive && strcmp(kit.hex,'619539c90de07ed8b91ec2fea6f2bfb00e621962715c0167e5d3b9f4c18b735b'));
validateattributes(duration,{'double'},{'scalar','>=',1,'<=',60});
assert(isvector(ports) && ~isempty(ports) && numel(ports)<=10 && all(ismember(ports,[1 2])));
for key={'Mode','Lease','Load A','AS Port','Test word'}
    assert(str2double(get_param([m '/' key{1}],'Value'))==0);
end
previous=Simulink.sdi.getAllRunIDs;
cleanup=onCleanup(@()halt(m));
set_param(m,'SimulationCommand','connect');
t=tic;
while strcmp(get_param(m,'ExtModeConnected'),'off') && toc(t)<15,pause(.1);end
assert(strcmp(get_param(m,'ExtModeConnected'),'on'));
set_param(m,'SimulationCommand','start');pause(1);
fprintf('Host %s, target %s\n',get_param(m,'SimulationStatus'),get_param(m,'ExtModeTargetSimStatus'));
CMFOC_Tune(m);
for k=1:numel(ports)
    assert(strcmp(get_param(m,'ExtModeTargetSimStatus'),'running'));
    set_param([m '/AS Port'],'Value',num2str(ports(k)));pause(.1);
    set_param([m '/Test word'],'Value',num2str(1100+k));
    fprintf('AS READY port=%d seconds=%g\n',ports(k),duration);
    pause(duration);
    set_param([m '/Test word'],'Value','0');pause(.06);
end
set_param([m '/AS Port'],'Value','0');pause(.3);
halt(m);pause(2);
ids=setdiff(Simulink.sdi.getAllRunIDs,previous,'stable');
assert(~isempty(ids),'未记录新数据，请检查 SDI 存储空间。');
r=Simulink.sdi.getRun(ids(end));
parts=cell(1,4);
for i=1:r.SignalCount
    s=r.getSignalByIndex(i);
    if strcmp(s.Name,'M1_FRAME'),a=s.Values;end
    if strcmp(s.Name,'AS_FRAME'),v=s.Values;end
    n=regexp(s.Name,'^AS_FRAME\(([1-4]),1\)$','tokens','once');
    if ~isempty(n),parts{str2double(n{1})}=s.Values;end
end
if ~exist('v','var')
    for i=1:4
        assert(~isempty(parts{i})&&isequal(parts{i}.Time,a.Time));
        v.Time=a.Time;v.Data(:,i)=parts{i}.Data;
    end
end
file=tempname(fullfile(fileparts(fileparts(mfilename('fullpath'))),'build'));
save([file '.mat'],'a','v','ports');fprintf('Saved %s.mat\n',file);
rows=as5600_trace(a,v,ports);
cfg=CMFOC_Config('ABZ');
assert(isequal(single(a.Data(end,27:29)),single([1 cfg.Speed.Kp cfg.Speed.Ki])),'速度参数回读不匹配。');
disp('PROFILE ECHO PASS')
end
function halt(m)
if strcmp(get_param(m,'ExtModeConnected'),'on')
    set_param(m,'SimulationCommand','stop');
    t=tic;
    while strcmp(get_param(m,'ExtModeConnected'),'on') && toc(t)<10,pause(.1);end
end
end
