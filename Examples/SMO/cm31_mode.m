function cm31_mode(action)
% 模型首页的模式入口。只切换界面和调度，不连接串口，不触发运行。
m='CM31_M1_XCP';
loop=[m '/离线闭环'];
if strcmp(action,'foc')
    open_system([loop '/双环 FOC'],'force');return
end
sync=strcmp(action,'sync');
if sync
    action=get_param(m,'SimulationMode');
    if strcmp(action,'external')
        CMFOC_Check(fileparts(get_param(m,'FileName')),true);
    end
else
    assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && ...
        strcmp(get_param(m,'ExtModeConnected'),'off'),'切换前请先停止并断开外部模式。');
    assert(any(strcmp(action,{'normal','external'})));
    set_param([m '/Mode'],'Value','0');
    set_param([m '/Lease'],'Value','0');
    set_param(m,'SimulationMode',action);
end
switch action
    case 'normal'
        comment='off'; step='0.00005'; duration='3'; outputs='on';
    case 'external'
        comment='on'; step='0.001'; duration='inf'; outputs='off';
    otherwise
        error('本工程支持 Normal 与 External 两种模式。');
end
if ~strcmp(get_param(loop,'Commented'),comment)
    set_param(loop,'Commented',comment);
end
if ~sync || str2double(get_param(m,'FixedStep'))~=str2double(step)
    set_param(m,'FixedStep',step,'StopTime',duration);
end
if ~sync
    set_param(m,'ReturnWorkspaceOutputs',outputs);
    if strcmp(action,'normal'),open_system(loop,'force');else,open_system(m);end
end
end
