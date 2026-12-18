function CMFOC_CancelNative(m)
% 让原生启动回调退出后再恢复 Normal。只作用于本次自动准备的模型。
obj=get_param(m,'Object');
if ~isappdata(obj,'CM31AutoActive'),return,end
t=timer('ExecutionMode','singleShot','StartDelay',0.2,'TimerFcn',@(~,~)restore(obj),...
    'StopFcn',@(src,~)delete(src));
start(t);
end

function restore(obj)
if ~isvalid(obj) || ~isappdata(obj,'CM31AutoActive'),return,end
m=obj.Name;
if strcmp(get_param(m,'SimulationStatus'),'stopped') && strcmp(get_param(m,'ExtModeConnected'),'off') && ...
        strcmp(get_param(m,'SimulationMode'),'external') && strcmp(get_param(m,'Dirty'),'off')
    rmappdata(obj,'CM31AutoActive');
    CMFOC_Project('normal',m);
    disp('CMFOC returned to Normal after cancellation');
end
end
