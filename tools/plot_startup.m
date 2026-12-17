function plot_startup(csv,png)
% 实机强拖到 SMO 接管。仅使用现有 CSV，不会打开发送端。
b=readtable(csv);
assert(all(b.Fault==0) && b.Pwm(end)==0);
b=b(b.State==8 & b.Pwm>0,:);
t=b.Time_s-b.Time_s(1);
% 依据该版固件的两段限速重建参考，上传量化误差约一帧。
r=min(b.Command_rpm,100*min(.3,t)+340*max(0,t-.3));
handoff=.3+(155-30)/340;
f=figure('Visible','off','Color','w','Position',[40 40 1100 700]);
cleanup=onCleanup(@() close(f));
L=tiledlayout(f,2,1,'Padding','compact');
title(L,sprintf('CMFOC3.1    |    Forced start and SMO takeover    ·    %d Hz XCP',round(1/median(diff(t)))));
nexttile;plot(t,b.Feedback_rpm,t,b.Smo_rpm,t,r,'k--');
ylabel('Speed (rpm)');legend('ABZ','SMO','Ramp (reconstructed)','Location','northwest','AutoUpdate','off');
xline(handoff,':','155 rpm');grid on;xlim([0 2.5]);
nexttile;plot(t,b.Id_A,t,b.Iq_A);ylabel('Current (A)');xlabel('Time since forced acceleration (s)');
legend('Id','Iq','Location','northeast','AutoUpdate','off');
xline(handoff,':','SMO');grid on;xlim([0 2.5]);
exportgraphics(f,png,'Resolution',125);
end
