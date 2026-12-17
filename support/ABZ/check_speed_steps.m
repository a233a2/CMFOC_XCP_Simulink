function result=check_speed_steps(csv)
% 离线复核在线调速。用板端回读的指令切分平台，不使用主机计时时间。
if nargin<1,csv=fullfile(fileparts(mfilename('fullpath')),'build','tune.csv');end
a=readtable(csv);
assert(all(a.Errors==0 & a.Fault==0 & a.Pwm<=1) && a.Pwm(end)==0);
q=find(a.Mode==2 & a.State==8 & a.Pwm==1);
assert(numel(q)>1400 && all(diff(q)==1) && any(a.State(q(end)+1:end)==9),'闭环未连续运行到定时结束');
b=a(q,:);
stride=median(diff(b.Step));
assert(ismember(stride,[1 2]) && all(diff(b.Step)==stride) && max(diff(b.Time_s))<.0021,'闭环采集丢帧');
edges=[1;find(diff(b.Command_rpm)~=0)+1;height(b)+1];
assert(isequal(b.Command_rpm(edges(1:end-1)),[300;450;300]),'板端指令顺序异常');
result=zeros(3,6);
for i=1:3
    s=b(edges(i):edges(i+1)-1,:);
    goal=s.Command_rpm(1);
    n=200/stride;assert(height(s)>=n);
    tail=s(end-n+1:end,:);
    rpm=abs(diff(tail.Count([1 end])))*60/10000/diff(tail.Time_s([1 end]));
    hit=find(abs(s.Feedback_rpm-goal)<=5,1);
    assert(~isempty(hit),'未进入目标 ±5 rpm');
    result(i,:)=[goal s.Time_s(1)-b.Time_s(1) s.Time_s(hit)-s.Time_s(1) rpm mean(tail.Feedback_rpm) std(tail.Feedback_rpm)];
end
disp(array2table(result,'VariableNames',{'Goal','Closed_s','FirstHit_s','CountRpm','MeanRpm','StdRpm'}));
assert(all(abs(result(:,4)-result(:,1))<5 & abs(result(:,5)-result(:,1))<5 & result(:,6)<5),'末 0.2 s 速度波动或误差偏大');
end
