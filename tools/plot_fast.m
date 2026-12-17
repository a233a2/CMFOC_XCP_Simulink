function plot_fast
% 只读取本地文件，比较两个独立试验。时间零点为制动斜坡起点。
f=figure('Visible','off','Color','w','Position',[0 0 1250 700]);
cleanup=onCleanup(@()close(f));
L=tiledlayout(f,2,2,'Padding','compact');
for k=1:2
    a=readtable(fullfile(fileparts(which('validate_link')),'build',sprintf('fast_%dA.csv',k)));
    assert(~any(a.Fault) && ~any(a.Errors) && a.Pwm(end)==0)
    b=a(a.Pwm==3,:);
    j=find(b.BrakeRef_A>0,1);
    h=find(diff(b.BrakeRef_A)<-0.0001,1)+1;
    t=b.Time_s-b.Time_s(j);
    ix=t>=-.45 & t<=t(h)+.85;
    p=nexttile(L,k);
    plot(t(ix),b.Feedback_rpm(ix),'Color',[.06 .37 .63]);hold on
    if ismember('Smo_rpm',b.Properties.VariableNames)
        plot(t(ix),b.Smo_rpm(ix),'Color',[.79 .44 .12]);
        legend('ABZ','SMO','AutoUpdate','off','Orientation','horizontal');
    end
    yline(1200,'--');ylabel('M1 (rpm)');title(sprintf('1200 rpm    |    M2 %d A',k));
    q=nexttile(L,k+2);
    plot(t(ix),b.Iq_A(ix),t(ix),b.BrakeIq_A(ix),t(ix),b.BrakeRef_A(ix),'k--');
    legend('M1 Iq','M2 brake Iq','M2 ref','AutoUpdate','off','Orientation','horizontal');
    xlabel('Time from load ramp (s)');ylabel('Current (A)');
    for ax=[p q]
        grid(ax,'on');xlim(ax,[-.45 t(h)+.85]);xline(ax,0,':');xline(ax,t(h),':');
    end
end
exportgraphics(f,fullfile(fileparts(which('validate_link')),'build','fast.png'),'Resolution',120);
end
