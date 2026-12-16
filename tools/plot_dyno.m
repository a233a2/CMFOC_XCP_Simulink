function stats=plot_dyno(csv,png)
% 仅分析已采集的实机 CSV，不连接串口。所有曲线保留 XCP 原始 上传样点。
root=fileparts(fileparts(mfilename('fullpath')));
if nargin<1,csv=fullfile(root,'models','build','dyno.csv');end
if nargin<2,png=fullfile(root,'models','build','dyno.png');end
a=readtable(csv);
assert(all(a.Errors==0 & a.Fault==0) && a.Pwm(end)==0);
b=a(a.Mode==5 & a.State==8 & a.Pwm==3,:);
stride=median(diff(b.Step)); hz=1000/stride;
assert(ismember(stride,[1 2]) && height(b)>800 && all(diff(b.Step)==stride) && max(diff(b.Time_s))<.0021);
% 以给定开始上升、开始下降为边沿，卸载斜坡也包含在速度极值窗口内。
moving=abs(diff(b.BrakeRef_A))>2e-4;
ix=find(moving & ~[false;moving(1:end-1)])+1;
assert(numel(ix)==4,'需要两次加载和卸载');
t=b.Time_s-b.Time_s(ix(1)); edges=t(ix);
goal=median(b.Command_rpm);
amps=[max(b.BrakeRef_A(ix(1):ix(2))) max(b.BrakeRef_A(ix(3):ix(4)))];
stats=zeros(4,6);
for i=1:4
    range=ix(i):ix(i)+round(.3*hz)-1;
    pre=ix(i)-round(.3*hz):ix(i)-1;post=ix(i)+round(.36*hz):ix(i)+round(.8*hz)-1;
    if mod(i,2)==1
        [v,j]=min(b.Feedback_rpm(range));
        assert(abs(mean(b.BrakeIq_A(post))-amps((i+1)/2))<.02);
        assert(mean(b.Iq_A(post))-mean(b.Iq_A(pre))>.5*amps((i+1)/2));
    else
        [v,j]=max(b.Feedback_rpm(range));
    end
    stats(i,:)=[edges(i),v,(j-1)*stride,mean(b.Feedback_rpm(post)),mean(b.Iq_A(post)),mean(b.BrakeIq_A(post))];
end
disp(array2table(stats,'VariableNames',{'Edge_s','Extreme_rpm','Time_ms','After_rpm','Drive_A','Brake_A'}));
f=figure('Visible','off','Color','white','Position',[5 5 1180 820]);cleanup=onCleanup(@()close(f));
L=tiledlayout(f,4,1,'Padding','compact','TileSpacing','compact');
title(L,sprintf('CMFOC3.1    |    SMO    ·    Kinco 200 W    ·    %d rpm    ·    %d Hz XCP',goal,hz),'FontSize',17);
blue=[.04 .34 .63];orange=[.84 .3 .05];green=[0 .47 .39];gray=[.30 .36 .43];
xlim1=[-.53 edges(end)+.81];
p=nexttile(L,[2 1]);
plot(t,b.Feedback_rpm,'Color',blue,'LineWidth',1.05);hold on
plot(t,b.Smo_rpm,'Color',[.67 .45 .72],'LineWidth',.65)
legend('ABZ','SMO','Location','southwest','Box','off','AutoUpdate','off','Orientation','horizontal');
span=max(20,ceil(1.55*max(abs(b.Feedback_rpm(t>=xlim1(1) & t<=xlim1(2))-goal))));
yline(goal,'--','Color',gray);ylim(goal+[-span span]);ylabel('M1 speed   /   rpm');
for k=1:4
    xx=stats(k,1)+stats(k,3)/1000; yy=stats(k,2);
    plot(xx,yy,'o','MarkerFaceColor',orange,'MarkerEdgeColor','w','MarkerSize',7);
    text(xx,yy+.13*span*sign(yy-goal),sprintf('%.2f',yy),'HorizontalAlignment','center','FontSize',11,'FontWeight','bold','Color',orange);
end
p(2)=nexttile;
plot(t,b.Iq_A,'Color',green,'LineWidth',1);ylim([0 max(.7,max(b.Iq_A)*1.15)]);ylabel('M1   /   Iq (A)');
p(3)=nexttile;
plot(t,b.BrakeIq_A,'Color',orange,'LineWidth',1);hold on
plot(t,b.BrakeRef_A,'--','Color',gray,'LineWidth',1.2);ylim([-.10 max(.30,1.32*max(amps))]);ylabel('M2   /   brake Iq (A)');
legend('Measured','Reference','Box','off','AutoUpdate','off','Location','northwest','Orientation','horizontal');
xlabel('Seconds from first load step');
for k=1:3
    x=p(k);x.XLim=xlim1;x.Box='off';x.FontSize=11;grid(x,'on');x.GridAlpha=.1;
    for i=1:4,xline(x,edges(i),':','Color',gray);end
end
for k=[1 3]
    text(p(1),mean(edges(k:k+1)),goal+.85*span,sprintf('M2   %.2f A',amps((k+1)/2)),'FontSize',12,'HorizontalAlignment','center','FontWeight','bold','Color',gray);
end
exportgraphics(f,png,'Resolution',130);
end
