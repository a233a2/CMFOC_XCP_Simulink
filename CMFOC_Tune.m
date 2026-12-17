function CMFOC_Tune(m)
% 在当前已连接的无驱动项目应用参数，忽略无关目录的 PreRUN。
assert(strcmp(get_param(m,'SimulationStatus'),'running')&&strcmp(get_param(m,'ExtModeConnected'),'on'),...
    '请先连接并运行外部模式。');
if strcmp(m,'CM31_M1_XCP')
    CMFOC_Apply;return
end
assert(strcmp(get_param(m,'Tag'),'CMFOC31Project'),'请在 CMFOC 模型中操作。');
folder=fileparts(get_param(m,'FileName'));
cfg=CMFOC_Project('config',folder);
stamp=jsondecode(fileread(fullfile(folder,'.cm31',m,'stamp.json')));
fields={'Reference','Gain','Bias','Limit'};
assert(stamp.noDrive && isequaln(rmfield(cfg,[fields {'Port'}]),rmfield(stamp.cfg,fields)),...
    '硬件配置已改变。请停止并重新构建。');
for i=1:numel(fields)
    name=fields{i};
    set_param([m '/' name],'Value',sprintf('%.17g',cfg.(name)));
end
disp('已依次请求四个值。在 BOARD_FRAME 检查算法输出与参数回读。');
end
