function deng_smoke(plotPath)
% 在独立副本修改 PreRUN，验证默认工况、持续堵转及解除负载。无硬件操作。
root=fileparts(fileparts(mfilename('fullpath')));addpath(root,fullfile(root,'tools'));
deng_guard_smoke
d=tempname(fullfile(root,'build'));mkdir(d);
m='DengRegression';assert(~bdIsLoaded(m)&&isempty(which(m)));
CMFOC_New(fullfile(d,[m '.slx']),'deng');
cleanup=onCleanup(@()close_system(m,0));
pr=fullfile(d,'PreRUN.m');original=fileread(pr);
if nargin,fig=figure('Visible','off','Color','w','Position',[30 30 1050 600]);closer=onCleanup(@()close(fig));end
for k=1:4
    loadNm=[.025 .04 .08 .08];finish=[.7 .7 .7 .95];
    text=strrep(original,'0.025;',sprintf('%.4f;',loadNm(k)));
    writelines(strrep(text,'0.7;',sprintf('%.3f;',finish(k))),pr);
    result=sim(m);data=result.logsout.getElement('SIM_FRAME').Values;
    v=double(data.Data);t=data.Time;
    assert(size(v,2)==8 && all(isfinite(v),'all') && max(abs(v(:,3)))<=1.00001);
    if k==4
        idx=find(v(:,7),1);assert(t(idx)>.75 && t(idx)<.80 && all(v(idx:end,7)==3) && v(end,3)==0);
    else
        assert(all(v(:,7)==0) && abs(mean(v(t>.93,4))-300)<5);
        if k<=2,assert(abs(mean(v(t>.60 & t<.69,4))-300)<5);end
    end
    fprintf('LOAD %.3f / %.2fs | min %.1f max %.1f rpm | peak Iq %.3f A | final %d\n',...
        loadNm(k),finish(k)-.4,min(v(t>.4,4)),max(v(:,4)),max(abs(v(:,2))),v(end,7));
    if nargin && (k==1 || k==4)
        col=1+(k==4);
        for j=1:2
            subplot(2,2,col+2*(j-1));
            if j==1
                plot(t,v(:,4),'Color',[.04 .38 .51]);ylabel('AS5600 speed (rpm)');yline(300,':');
                title(sprintf('Normal    |    %.3f N·m    /    %d ms',loadNm(k),round(1000*(finish(k)-.4))));
            else
                plot(t,v(:,2),'Color',[.05 .49 .39]);ylabel('Iq (A)');xlabel('Time (s)');yline(1,':');
            end
            grid on;xline(.4,'--','Load');
            if k==4,xline(t(idx),'r--','Stall trip');else,xline(.7,'--','Release');end
        end
    end
end
if nargin,exportgraphics(fig,plotPath,'Resolution',140);end
disp('DENG MODEL PASS');
end
