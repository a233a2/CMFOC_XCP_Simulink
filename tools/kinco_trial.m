function kinco_trial(test,expected)
% 仅适用于已烧录的 CMFOC31 双 Kinco 对拖例程。每次独立连接，不会自动进入下一档。
assert(nargin==2 && ismember(string(test),["idle","ready","trial","repeat","align","dyno"]));
test=char(test);
m='DualFOC';d=fileparts(get_param(m,'FileName'));
assert(strcmp(get_param(m,'Dirty'),'off') && strcmp(get_param(m,'ExtModeConnected'),'off'),'请关闭后重新打开已保存的模型。');
CMFOC_Project('external',m);
CMFOC_Project('verify',m);[cfg,schema,values]=CMFOC_Project('config',d);
stamp=jsondecode(fileread(fullfile(d,'.cm31',m,'stamp.json')));
assert(~isfield(cfg,'KincoNative')||~cfg.KincoNative,'原生模式请用 Monitor & Tune。');
assert(cfg.KincoBench && cfg.LoadA==0 && cfg.Reference==30);
assert(isequal(stamp.noDrive,strcmp(test,'idle')));
for n={'M1_Enable','M2_Enable'},assert(strcmp(get_param([m '/' n{1}],'Value'),'0'));end
assert(stamp.native && strcmpi(stamp.hex,expected),'请核对实际烧录的 HEX 摘要。');
if ~ismember(string(test),["idle","ready"])
    msg=sprintf('即将运行 %s，可能突然转动。请确认两机停稳、抱闸释放、防护固定、人员远离、24 V / 5 A、现场可断电。',test);
    assert(strcmp(questdlg(msg,'Kinco 台架','运行','取消','取消'),'运行'),'已取消');
end
ids=Simulink.sdi.getAllRunIDs;done=onCleanup(@()finish(m));
set_param(m,'SimulationCommand','connect');waitforstate(m,'ExtModeConnected','on');
set_param(m,'SimulationCommand','start');waitforstate(m,'ExtModeTargetSimStatus','running');pause(1);
seq=100;
if strcmp(test,'idle')||strcmp(test,'ready')
 pause(3);
else
 assert(ismember(test,{'trial','align','dyno','repeat'}));
 if strcmp(test,'align'),seq=50100;end
 pulse();pause(.1);
 if strcmp(test,'align')
    put('Reference',0);put('M2_Enable',1);cycle(3);
 elseif strcmp(test,'dyno')
    put('Reference',240);put('M1_Enable',1);cycle(4.2);
    put('Reference',300);cycle(.9);
    put('LoadA',.1);put('M2_Enable',1);cycle(.85);
    put('M2_Enable',0);cycle(.7);put('LoadA',.2);put('M2_Enable',1);cycle(.85);
    put('M2_Enable',0);cycle(.7);put('LoadA',0);put('Reference',240);cycle(.65);
 else
    put('Reference',30);put('M1_Enable',1);cycle(4.6);
 end
 put('M2_Enable',0);put('M1_Enable',0);pause(2);
end
finish(m);pause(2);a=setdiff(Simulink.sdi.getAllRunIDs,ids,'stable');assert(~isempty(a));
run=CMFOC_Waves(m,1,false);n=CMFOC_WaveNames;n(11:12)={'控制状态','实测母线电压 (V)'};
for j=1:12
 sig=run.getSignalsByName(n{j});v=sig(1).Values;
 if j==1,t=v.Time;x=zeros(numel(t),12);else,assert(isequal(t,v.Time));end
 x(:,j)=double(v.Data(:));
end
out=fullfile(d,'.cm31','runs');if ~isfolder(out),mkdir(out);end
stage=test;test=[test '_' char(datetime('now','Format','yyyyMMdd_HHmmss'))];
save(fullfile(out,[test '.mat']),'x','t');writematrix([t x],fullfile(out,[test '.csv']));
fprintf('%s n=%d gap=%g fault=%g peak=%g bus=[%g,%g] speedEnd=%g\n',test,numel(t),max(diff(t)),max(x(:,8)),max(x(:,10)),min(x(:,12)),max(x(:,12)),x(end,2));
disp(unique(x(:,11))');assert(all(x(:,8)==0)&&all(x(:,12)>22 & x(:,12)<26)&&max(diff(t))<.00101);
assert(all(isfinite(x),'all')&&max(abs(x(end-99:end,2)))<3,'结束时轴未停稳或数据无效。');
switch stage
 case {'trial','repeat'}
    rpm=x(x(:,11)==8 & abs(x(:,1)-30)<.01,2);
    assert(numel(rpm)>=400 && abs(mean(rpm(end-399:end))-30)<3,'30 rpm 未稳定闭环。');
 case 'align'
    assert(any(x(:,11)==9),'M2 未完成定位。');
 case 'dyno'
    for level=[.1 .2]
        z=x(x(:,11)==8 & abs(x(:,1)-300)<.01 & abs(x(:,5)+level)<1e-4,:);
        assert(size(z,1)>=400 && abs(mean(z(end-399:end,2))-300)<5 && ...
            abs(mean(z(end-399:end,6))+level)<.025,'未验证指定加载档位。');
    end
 otherwise
    assert(all(x(:,11)==1),'待机状态异常。');
end
 function pulse
    seq=seq+1;
    frame=CMFOC_Packet(schema,values,stamp.id,seq);
    set_param([m '/Calibration'],'Value',mat2str(double(frame),17));
 end
 function cycle(dur)
    tt=tic;
    while toc(tt)<dur
       assert(strcmp(get_param(m,'ExtModeTargetSimStatus'),'running'));
       pulse();pause(.075);
    end
 end
 function put(name,v)
    set_param([m '/' name],'Value',sprintf('%.17g',double(single(v))));
 end
end
function waitforstate(m,k,val)
t0=tic;while ~strcmp(get_param(m,k),val)&&toc(t0)<12,pause(.05);end
assert(strcmp(get_param(m,k),val));
end
function finish(m)
if strcmp(get_param(m,'ExtModeConnected'),'on')
 try,set_param([m '/M2_Enable'],'Value','0');set_param([m '/M1_Enable'],'Value','0');catch,end
 set_param(m,'SimulationCommand','stop');pause(1);
end
end
