function CMFOC_AutoNative(m,cfg,args)
% Normal 保留离线对象。R2024b 的硬件选项卡在启动前临时选择 external。
if ~strcmp(version('-release'),'2024b') || ...
        ~any(strcmp(coder.make.getToolchains,'GNU Tools for ARM Embedded Processors')),return,end
obj=get_param(m,'Object');
CMFOC_PrepareNative(m,'',cfg,args,'register');
if ~isappdata(obj,'CM31NativeListener')
    listener=addlistener(obj,{'TemporaryMenuSimulationMode','UseTemporaryMenuSimulationMode'},...
        'PostSet',@(~,ev)prepare(ev.AffectedObject));
    setappdata(obj,'CM31NativeListener',listener);
end
end

function prepare(obj)
m=obj.Name;
if isappdata(obj,'CM31Preparing') || ~strcmp(get_param(m,'HardwareBoard'),'CMFOC31 XCP Diagnostic') || ...
        ~strcmp(get_param(m,'SimulationStatus'),'stopped') || ~strcmp(get_param(m,'ExtModeConnected'),'off')
    return
end
if strcmp(get_param(m,'UseTemporaryMenuSimulationMode'),'off')
    if isappdata(obj,'CM31AutoActive')
        rmappdata(obj,'CM31AutoActive');
        if strcmp(get_param(m,'Dirty'),'off')
            CMFOC_Project('normal',m);
            disp('CMFOC returned to Normal');
        end
    end
    return
end
if ~strcmp(get_param(m,'TemporaryMenuSimulationMode'),'external') || ~strcmp(get_param(m,'SimulationMode'),'normal')
    return
end
setappdata(obj,'CM31Preparing',true);
done=onCleanup(@()rmappdata(obj,'CM31Preparing'));
try
    disp('CMFOC AUTO PREPARE');
    CMFOC_Project('native',m);
    setappdata(obj,'CM31AutoActive',true);
    if isappdata(obj,'CM31Failure'),rmappdata(obj,'CM31Failure');end
catch err
    % 属性监听器抛出的异常可能仅产生警告。让模型初始化及下载校验同时拦截。
    setappdata(obj,'CM31Failure',err);
    warning('CMFOC:Preparation','%s',err.message);
end
end
