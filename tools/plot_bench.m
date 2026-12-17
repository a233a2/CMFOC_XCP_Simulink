function plot_bench(csv,png)
% 只读取 validate_link 保存的 CSV。时间零点是实机 PWM 首次有效。
root=fileparts(fileparts(mfilename('fullpath')));
if nargin<1,csv=fullfile(root,'Examples',getappdata(0,'CMFOC31Example'),'build','trial_30.csv');end
if nargin<2,png=fullfile(root,'Examples',getappdata(0,'CMFOC31Example'),'build','bench.png');end
a=readtable(csv);
start=find(a.Pwm==1,1);
t=a.Time_s-a.Time_s(start);
q=a.State==8 & a.Pwm==1 & a.Mode==2;
assert(nnz(q)>2,'没有实机闭环段');
j=find(q,1); k=find(q,1,'last');
ix=find(q);
% 变速试验只统计末段给定的最后 0.2 s，避免把减速过程算作稳态。
hz=round(1/median(diff(t)));window=round(.8*hz);
if any(diff(a.Command_rpm(ix))~=0),window=round(.2*hz);end
ix=ix(max(1,end-window+1):end);
rpm=(a.Count(ix(end))-a.Count(ix(1)))*60/10000/(t(ix(end))-t(ix(1)));
fprintf('CLOSED %d / within 5 rpm %d, last %.3f s: mean %.2f by count, %.2f +/- %.2f rpm by feedback\n', ...
 nnz(q),nnz(q & abs(a.Feedback_rpm-a.Command_rpm)<5),t(k)-t(ix(1)),rpm,mean(a.Feedback_rpm(ix)),std(a.Feedback_rpm(ix)));
f=figure('Visible','off','Color','white','Position',[10 10 1080 760]);
cleanup=onCleanup(@() close(f));
L=tiledlayout(f,3,1,'TileSpacing','compact','Padding','compact');
title(L,sprintf('CMFOC3.1   /   Kinco 200 W     M1 + passive M2     |     XCP %d Hz',hz));
blue=[.02 .34 .63]; green=[.0 .50 .42]; orange=[.88 .31 .09];
ax=nexttile;
plot(t,a.Raw_rpm,'Color',blue,'LineWidth',1.35);hold on
plot(t(q),a.Command_rpm(q),'--','Color',orange,'LineWidth',1.4);
ylabel('ABZ  (rpm)');legend('Measured shaft speed','Command in closed loop','Location','northwest','Box','off','AutoUpdate','off');
title(sprintf('Last %.2f s in closed loop     |     %.2f rpm from encoder displacement',t(k)-t(ix(1)),rpm));
ax(2)=nexttile;
plot(t,a.Ia_A,'Color',blue);hold on
plot(t(q),a.Iq_A(q),'Color',green,'LineWidth',1.2);
plot(t(q),a.IqRef_A(q),'--','Color',orange,'LineWidth',1);
ylabel('Current  (A)');legend('Phase A','Iq','Iq reference','Location','southwest','Orientation','horizontal','Box','off','AutoUpdate','off');
ax(3)=nexttile;
plot(t,(a.Count-a.Count(start))/10000,'Color',green,'LineWidth',1.6);hold on
z=find(diff(a.Z)>0)+1;
scatter(t(z),(a.Count(z)-a.Count(start))/10000,42,orange,'filled');
ylabel('ABZ  (turns)');xlabel('Time from PWM enable  (s)');turns=(a.Count-a.Count(start))/10000;
span=max(1,max(abs(turns)));ylim([min(turns)-.12*span max(turns)+.23*span]);
legend('Shaft displacement','Z pulse','Location','northwest','Box','off','AutoUpdate','off');
for i=1:3
    x=ax(i);grid(x,'on');x.XLim=[-.15 t(k)+.55];x.Box='off';x.FontSize=11;
    xline(x,t(j),':','Color',[.2 .3 .4]);xline(x,t(k)+1/hz,':','Color',[.2 .3 .4]);
end
xline(ax(3),t(find(a.State==4,1)),':','Sweep','LabelVerticalAlignment','middle');
text(ax(3),t(j)+.05,.73*span,'Closed loop');text(ax(3),t(k)+.05,.18*span,'PWM off');
exportgraphics(f,png,'Resolution',140);
end
