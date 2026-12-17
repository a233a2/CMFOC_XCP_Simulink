function CMFOC_Load(folder,cfg)
% 用户运行 PreRUN 时更新工作区，禁止跨例程覆盖运行中的参数。
[~,profile]=fileparts(folder);
m='CM31_M1_XCP';
if bdIsLoaded(m)
    assert(strcmpi(get_param(m,'FileName'),fullfile(folder,[m '.slx'])), ...
        '请先关闭另一例程，避免覆盖其工作区参数。');
    assert(strcmp(get_param(m,'SimulationStatus'),'stopped') && ...
        strcmp(get_param(m,'ExtModeConnected'),'off'),'请停止并断开后再运行 PreRUN。');
    CMFOC_Serial(m,cfg);
else
    CMFOC_Select(profile);
end
assignin('base','FOC',rmfield(cfg,'Port'));
fprintf('%s 参数已加载 | %s | %d baud\n',profile,cfg.Port,cfg.Baud);
end
