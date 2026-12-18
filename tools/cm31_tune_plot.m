function cm31_tune_plot(trace,file)
% 从 tune_smoke 返回的实际生成代码测试记录绘图，每毫秒保留一个快环快照。
assert(isequal(size(trace),[2500 4])&&all(isfinite(trace(:))));
ms=(1:2500)-1000;
f=figure('Visible','off','Color','w','Position',[50 50 1000 590]);
cleanup=onCleanup(@()close(f));
L=tiledlayout(f,2,1,'TileSpacing','compact','Padding','compact');
title(L,'MotorLab    |    虚拟 Kinco 双环 FOC    ·    生成代码离线测试','FontName','Microsoft YaHei','FontSize',15);
for i=1:2
    ax=nexttile(L);hold(ax,'on');
    measured=plot(ms,trace(:,2*i-1),'Color',[0 .39 .56],'LineWidth',1.8);
    reference=plot(ms,trace(:,2*i),'--','Color',[.88 .42 .10],'LineWidth',1.2);
    xline(0,':','Color',[.36 .42 .44]);xline(500,':','Color',[.36 .42 .44]);
    xlim([-100 720]);grid on;ax.GridAlpha=.12;ax.FontName='Microsoft YaHei';ax.FontSize=11;
    if i==1
        ylabel('转速  (rpm)');ylim([40 160]);
        text(15,150,'六项 PI × 0.97    /    给定 60 → 120 rpm','FontName',ax.FontName,'FontSize',11);
        text(507,150,'加载 0.005 N·m','FontName',ax.FontName,'FontSize',11);
        legend([measured reference],{'虚拟轴速','给定转速'},'Location','southeast','Orientation','horizontal','Box','off');
    else
        ylabel('Iq  (A)');xlabel('相对调参时刻  (ms)');
        legend([measured reference],{'反馈 Iq','给定 Iq*'},'Location','northeast','Orientation','horizontal','Box','off');
    end
end
exportgraphics(f,file,'Resolution',130);
end
