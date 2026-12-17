function data=validate_link(test,target)
% 静止采样和虚拟电机均无物理驱动。实机入口需明确调用，完成后自动停止。
if nargin<1,test='idle';end
assert(any(strcmp(test,{'idle','stream','virtual','hand','trial','tune','cycle','align','dyno','power','fast'})),'请使用完整的实验名称');
test=char(test);
if strcmp(test,'tune'),assert(nargin==1,'tune 使用固定的 300→450→300 rpm 序列');end
if nargin<2,target=30;end
if strcmp(test,'stream'),assert(isscalar(target) && target>=20 && target<=300,'stream 时长 20 至 300 秒');end
label=test; levels=[.1 .2]; speed=300;
if strcmp(test,'fast')
    assert(nargin==2 && isscalar(target) && ismember(target,[0 1 2]),'fast 需要指定 0、1 或 2 A');
    speed=1200;levels=target;
    label=sprintf('fast_%dA',target);
elseif strcmp(test,'power')
    assert(nargin==2 && isscalar(target) && ismember(target,[0.5 1]),'power 第二参数为 0.5 或 1 A');
    speed=600;
    if target==.5,levels=[.2 .5];else,levels=[.75 1];end
    label=sprintf('power_%dmA',round(1000*target));
elseif ~strcmp(test,'stream')
    assert(isscalar(target) && any(target==[30 150 300 450 600]) && (target==30 || strcmp(test,'trial')));
end
if strcmp(test,'trial'),label=sprintf('trial_%d',target);end
% 仅允许完整的试转命令，避免缩写造成误操作。
m='CM31_M1_XCP';folder=fileparts(mfilename('fullpath'));
assert(~bdIsLoaded(m),'请先保存并关闭 XCP 模型。');
kit=CMFOC_Check(fullfile(fileparts(fileparts(folder)),'Examples','ABZ'),true);
assert(~kit.noDrive || ismember(test,{'idle','stream','virtual','hand'}), ...
    '当前为禁止桥臂输出的诊断固件，仅允许静态采集和虚拟实验。');
cfg=CMFOC_Config('ABZ');
assert(isfile(fullfile(folder,'build','generated',[m '_ert_rtw'],'buildInfo.mat')), ...
    '首次使用或工程已迁移，请先在 MATLAB 执行 generate_code 生成本机 XCP 信息。');
assert(isfile(fullfile(fileparts(fileparts(folder)),'build','firmware',[m '.elf'])),'缺少配套的 XCP ELF，请查看 docs/DEPLOY.md。');
assert(any(strcmpi(serialportlist('available'),cfg.Port)),'串口不存在或被其他进程占用');
open_system(fullfile(fullfile(fileparts(fileparts(folder)),'Examples','ABZ'),[m '.slx']));
cleanup=onCleanup(@() close_test(m));
args=get_param(m,'ExtModeMexArgs');
set_param(m,'ExtModeMexArgs',['1' args(2:end)]);
sldiagviewer.diary('off');
protocol=fullfile(folder,'build',[label '-protocol.log']);
if isfile(protocol),delete(protocol);end
sldiagviewer.diary(protocol);
previous=Simulink.sdi.getAllRunIDs;
set_param(m,'SimulationCommand','connect');
deadline=tic;
while strcmp(get_param(m,'ExtModeConnected'),'off') && toc(deadline)<12,pause(.1);end
assert(strcmp(get_param(m,'ExtModeConnected'),'on'),'XCP connection failed');
set_param(m,'SimulationCommand','start');
pause(1);
assert(strcmp(get_param(m,'ExtModeConnected'),'on'));
fprintf('CONNECTED %s mode 0\n',test);
request=CMFOC_Apply;pause(.25);
write=@(name,x)set_param([m '/' name],'Value',num2str(x));
if strcmp(test,'stream')
    % 保持 Mode、Lease 和负载为零。只写回显字，验证整个链路。
    duration=tic;costs=zeros(1,100);
    for k=1:numel(costs)
        startWrite=tic;
        write('Test word',1000+k);
        costs(k)=toc(startWrite);
        pause(.06);
    end
    pause(max(0,target-toc(duration)));
    sorted=sort(costs);
    fprintf('SetParam host ms median %.2f p95 %.2f max %.2f\n',median(costs)*1000,1000*sorted(95),1000*sorted(end));
elseif strcmp(test,'hand')
    fprintf('HAND READY 45 s\n');pause(45);
elseif strcmp(test,'virtual')
    write('Speed rpm',30);write('Mode',1);pause(1.8);
    write('Speed rpm',60);pause(2);
    write('Speed rpm',30);pause(2);
    write('Mode',0);pause(.8);
elseif any(strcmp(test,{'cycle','align','dyno','power','fast'}))
    % 单个 XCP 会话。先撤销模式，再清除心跳，停稳后方可重新武装。
    if strcmp(test,'cycle')
        mode=3; durations=[11 5];
    elseif strcmp(test,'align')
        mode=4; durations=2.9;
    else
        mode=5; durations=8.7+0.65*(speed==600)+0.70*(speed==1200);
    end
    for duration=durations
        write('Load A',0);write('Speed rpm',speed);write('Mode',mode);
        k=0;clockStart=tic;prev=0;
        while toc(clockStart)<duration
            k=k+1;write('Lease',k);
            x=toc(clockStart);
            if mode==5
                u=x-0.65*(speed==600);
                if speed==1200
                    amps=levels(1)*(x>=7.05 && x<8.45);
                else
                    amps=levels(1)*(u>=4.5 && u<5.5)+levels(2)*(u>=6.5 && u<7.5);
                end
                if amps~=prev
                    set_param([m '/Load A'],'Value',sprintf('%.17g',double(single(amps))));
                    prev=amps;
                end
            end
            pause(.06);
        end
        write('Mode',0);write('Lease',0);write('Load A',0);pause(1.5);
    end
elseif strcmp(test,'tune')
    % 物理试验。以第一帧心跳为起点，调速和续期都经原生 XCP 写入。
    write('Speed rpm',300);write('Mode',2);
    write('Lease',1);start=tic;k=1;stage=1;
    while toc(start)<5.65
        pause(.06);
        k=k+1;write('Lease',k);
        elapsed=toc(start);
        if stage==1 && elapsed>=3.91
            write('Speed rpm',450);stage=2;
        elseif stage==2 && elapsed>=4.68
            write('Speed rpm',300);stage=3;
        end
    end
    write('Mode',0);write('Lease',0);pause(.8);
elseif strcmp(test,'trial')
    write('Speed rpm',target);write('Mode',2);
    for k=1:65
        write('Lease',k);pause(.085);
    end
    pause(.65);write('Mode',0);write('Lease',0);pause(.7);
else
    for k=1:12
        write('LED2',mod(k,2));write('Test word',100+k);pause(.23);
    end
    write('Speed rpm',60);pause(1);
    write('Speed rpm',30);pause(1);
end
set_param(m,'SimulationCommand','stop');
deadline=tic;
while strcmp(get_param(m,'ExtModeConnected'),'on') && toc(deadline)<10,pause(.1);end
assert(strcmp(get_param(m,'ExtModeConnected'),'off'));
pause(2);
sldiagviewer.diary('off');
txt=fileread(protocol);
ids=setdiff(Simulink.sdi.getAllRunIDs,previous,'stable');
assert(~isempty(ids),'No new SDI run');
run=Simulink.sdi.getRun(ids(end));
for i=1:run.SignalCount
    sig=getSignalByIndex(run,i);
    if strcmp(sig.Name,'M1_FRAME'),trace=sig.Values;break;end
end
assert(exist('trace','var')==1,'M1_FRAME missing');
t=trace.Time(:);
if size(trace.Data,1)==numel(t),data=reshape(trace.Data,numel(t),[]);else,data=reshape(trace.Data,29,[]).';end
data=double(data);
names={'Time_s','Mode','Command_rpm','Feedback_rpm','Raw_rpm','Count','Z','Bus_V','Ia_A','Ib_A','Id_A','Iq_A','IqRef_A','State','Fault','Pwm','Peak_us','Errors','Step','Echo','VirtualIa_A','M2Count','M2Rpm','BrakeRef_A','BrakeIq_A','M2Id_A','M2Ready','Profile','SpeedKp','SpeedKi'};
if strcmp(test,'idle'),names{21}='LED2_active';end
writetable(array2table([t data],'VariableNames',names),fullfile(folder,'build',[label '.csv']));
echo=all(single(data(:,27:29))==request,2);
assert(any(echo) && all(echo(data(:,1)~=0)),'算法或速度增益回读不匹配');
dt=diff(t);
fprintf('%s %d frames %.2f Hz max gap %.2f ms, bus %.2f..%.2f V, current peak %.3f A, peak %.2f us, errors %g\n',test,numel(t),1/mean(dt),max(dt)*1000,min(data(:,7)),max(data(:,7)),max(abs(data(:,8:9)),[],'all'),max(data(:,16)),max(data(:,17)));
fprintf('PWM %s state %s faults %s, raw count %d..%d change %+d Z %+d rpm %.1f..%.1f\n',mat2str(unique(data(:,15)).'),mat2str(unique(data(:,13),'stable').'),mat2str(unique(data(:,14)).'),min(data(:,5)),max(data(:,5)),data(end,5)-data(1,5),data(end,6)-data(1,6),min(data(:,4)),max(data(:,4)));
assert(contains(txt,'EXT_MODEL_STOP') && contains(txt,'EXT_DISCONNECT_CONFIRMED'),'Native disconnect confirmation missing');
assert(all(abs(dt-.001)<1e-6) && all(diff(data(:,18))==1) && numel(t)>500);
assert(all(isfinite(data),'all') && all(data(:,7)>22 & data(:,7)<26) && all(data(:,17)==0));
mask=1;
if strcmp(test,'align'),mask=2;elseif ismember(test,{'dyno','power','fast'}),mask=3;end
assert(all(ismember(data(:,15),[0 1 mask])) && data(end,15)==0);
if strcmp(test,'align'),assert(~any(data(:,15)==1));end
if ~ismember(test,{'trial','tune','cycle','align','dyno','power','fast'}),assert(all(data(:,15)==0));end
assert(all(data(:,14)==0),'检测到板端故障，请检查 CSV 的 Fault 列');
switch test
case 'stream'
    assert(all(data(:,1)==0) && all(ismember(1001:1100,data(:,19))) && numel(t)>=(target-1)*1000);
case 'idle'
    for k=1:12
        rows=find(data(:,19)==100+k);
        assert(numel(rows)>20 && all(data(rows(11:20),20)==mod(k,2)),'LED2 引脚回读失败');
    end
    assert(all(ismember(101:112,data(:,19))) && any(data(:,2)==60) && data(end,2)==30);
case 'virtual'
    for rpm=[30 60]
        seg=data(:,1)==1 & data(:,2)==rpm;
        assert(nnz(seg & abs(data(:,3)-rpm)<1)>200);
    end
    % Steady iq from viscous drag and PM torque, not a fixed current at all speeds.
    target=cfg.Drag*(60*2*pi/60)/(1.5*cfg.PolePairs*cfg.Flux);
    steady=data(:,1)==1 & data(:,2)==60 & abs(data(:,3)-60)<0.2;
    assert(nnz(steady)>300 && abs(mean(data(steady,11))/target-1)<0.08);
    assert(max(data(steady,20))>0.9*target && min(data(steady,20))< -0.9*target);
case 'cycle'
    on=data(:,15)==1;
    starts=find(diff([false;on])==1);ends=find(diff([on;false])==-1);
    assert(numel(starts)==2 && t(ends(1))-t(starts(1))>10 && t(starts(2))-t(ends(1))>1);
    for i=1:2
        assert(abs(mean(data(ends(i)-799:ends(i),3))-300)<5);
        assert(all(abs(data(ends(i)+500:ends(i)+700,4))<3));
    end
    fprintf('M1 on %.3f s, %.3f s\n',t(ends)-t(starts));
case 'align'
    assert(any(data(:,15)==2) && any(data(:,13)==9 & data(:,26)==1));
case {'dyno','power','fast'}
    assert(any(data(:,15)==3) && ~any(data(:,15)==2));
    for amp=levels
        ix=find(abs(data(:,23)-amp)<.001 & data(:,15)==3 & (speed~=1200 | data(:,3)>1100));
        assert(numel(ix)>600 && abs(mean(data(ix,24))-amp)<.02);
        tail=ix(end-399:end);
        fprintf('Brake %.2f A, measured %.3f A, drive %.3f A, rpm %.2f +/- %.2f\n',amp,mean(data(tail,24)),mean(data(tail,11)),mean(data(tail,3)),std(data(tail,3)));
        assert(abs(mean(data(tail,3))-speed)<5 && std(data(tail,3))<5+3*(speed==1200),'加载稳态速度未通过');
    end
case 'tune'
    check_speed_steps(fullfile(folder,'build','tune.csv'));
case 'trial'
    q=data(:,1)==2 & data(:,13)==8 & data(:,15)==1;
    ix=find(q);
    assert(nnz(q)>800 && any(data(:,13)==9),'未完成实机试验');
    ix=ix(end-799:end);
    rpm=abs(data(ix(end),5)-data(ix(1),5))*60/cfg.CPR/(t(ix(end))-t(ix(1)));
    v=data(ix,3);
    fprintf('Last 0.8 s: count %.2f, feedback %.2f +/- %.2f, iq %.3f, peak ref %.3f A\n',rpm,mean(v),std(v),mean(data(ix,11)),max(abs(data(q,12))));
    tol=max(5,0.025*target);
    if target==30,assert(nnz(q & abs(data(:,3)-30)<5)>450,'低速误差带样本不足');end
    assert(abs(rpm-target)<tol && std(v)<tol,'稳速未通过，请检查 trial CSV');
end
fprintf('PASS %s\n',test);
end

function close_test(m)
logCleanup=onCleanup(@()sldiagviewer.diary('off')); %#ok<NASGU>
if bdIsLoaded(m)
    if strcmp(get_param(m,'ExtModeConnected'),'on')
        set_param(m,'SimulationCommand','stop');
    end
    deadline=tic;
    while ~strcmp(get_param(m,'SimulationStatus'),'stopped') && toc(deadline)<15,pause(.1);end
    pause(.5);
    close_system(m,0);
end
sldiagviewer.diary('off');
end
