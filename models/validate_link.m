function data=validate_link(test,target)
% 静止采样和虚拟电机均无物理驱动。实机入口需明确调用，完成后自动停止。
if nargin<1,test='idle';end
assert(any(strcmp(test,{'idle','virtual','hand','trial','tune'})),'请使用完整的实验名称');
test=char(test);
if strcmp(test,'tune'),assert(nargin==1,'tune 使用固定的 300→450→300 rpm 序列');end
if nargin<2,target=30;end
assert(isscalar(target) && any(target==[30 150 300 450 600]) && (target==30 || strcmp(test,'trial')));
label=test;
if strcmp(test,'trial'),label=sprintf('trial_%d',target);end
% 仅允许完整的试转命令，避免缩写造成误操作。
m='CM31_M1_XCP';folder=fileparts(mfilename('fullpath'));
assert(~bdIsLoaded(m),'请先保存并关闭 XCP 模型。');
cfg=PreRUN;
assert(isfile(fullfile(folder,'build','generated',[m '_ert_rtw'],'buildInfo.mat')), ...
    '首次使用或工程已迁移，请先在 MATLAB 执行 generate_code 生成本机 XCP 信息。');
assert(isfile(fullfile(folder,'build','firmware',[m '.elf'])),'缺少配套的 XCP ELF，请查看 docs/DEPLOY.md。');
assert(any(strcmpi(serialportlist('available'),cfg.Port)),'串口不存在或被其他进程占用');
open_system(fullfile(folder,[m '.slx']));
cleanup=onCleanup(@() close_test(m));
args=get_param(m,'ExtModeMexArgs');
set_param(m,'ExtModeMexArgs',['1' args(2:end)]);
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
write=@(name,x)set_param([m '/' name],'Value',num2str(x));
if strcmp(test,'hand')
    fprintf('HAND READY 45 s\n');pause(45);
elseif strcmp(test,'virtual')
    write('Speed rpm',30);write('Mode',1);pause(1.8);
    write('Speed rpm',60);pause(2);
    write('Speed rpm',30);pause(2);
    write('Mode',0);pause(.8);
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
        write('Test word',100+k);pause(.23);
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
if size(trace.Data,1)==numel(t),data=reshape(trace.Data,numel(t),[]);else,data=reshape(trace.Data,20,[]).';end
data=double(data);
names={'Time_s','Mode','Command_rpm','Feedback_rpm','Raw_rpm','Count','Z','Bus_V','Ia_A','Ib_A','Id_A','Iq_A','IqRef_A','State','Fault','Pwm','Peak_us','Errors','Step','Echo','VirtualIa_A'};
writetable(array2table([t data],'VariableNames',names),fullfile(folder,'build',[label '.csv']));
dt=diff(t);
fprintf('%s %d frames %.2f Hz max gap %.2f ms, bus %.2f..%.2f V, current peak %.3f A, peak %.2f us, errors %g\n',test,numel(t),1/mean(dt),max(dt)*1000,min(data(:,7)),max(data(:,7)),max(abs(data(:,8:9)),[],'all'),max(data(:,16)),max(data(:,17)));
fprintf('PWM %s state %s faults %s, raw count %d..%d change %+d Z %+d rpm %.1f..%.1f\n',mat2str(unique(data(:,15)).'),mat2str(unique(data(:,13),'stable').'),mat2str(unique(data(:,14)).'),min(data(:,5)),max(data(:,5)),data(end,5)-data(1,5),data(end,6)-data(1,6),min(data(:,4)),max(data(:,4)));
assert(contains(txt,'EXT_MODEL_STOP') && contains(txt,'EXT_DISCONNECT_CONFIRMED'),'Native disconnect confirmation missing');
assert(all(dt>0) && abs(1/mean(dt)-500)<15 && numel(t)>500);
assert(all(isfinite(data),'all') && all(data(:,7)>22 & data(:,7)<26) && all(data(:,17)==0));
assert(all(data(:,15)<=1) && data(end,15)==0);
if ~ismember(test,{'trial','tune'}),assert(all(data(:,15)==0));end
assert(all(data(:,14)==0),'检测到板端故障，请检查 CSV 的 Fault 列');
switch test
case 'idle'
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
case 'tune'
    check_speed_steps(fullfile(folder,'build','tune.csv'));
case 'trial'
    q=data(:,1)==2 & data(:,13)==8 & data(:,15)==1;
    ix=find(q);
    assert(nnz(q)>800 && any(data(:,13)==9),'未完成实机试验');
    ix=ix(end-399:end);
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
