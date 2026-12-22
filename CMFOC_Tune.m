function CMFOC_Tune(m)
persistent seq
% 先校验所有参数，再发送快环参数组。四个普通命令仍独立写入。
assert(strcmp(get_param(m,'ExtModeTargetSimStatus'),'running')&&strcmp(get_param(m,'ExtModeConnected'),'on'),...
    '请先连接并运行外部模式。');
if strcmp(m,'CM31_M1_XCP')
    CMFOC_Apply;return
end
assert(strcmp(get_param(m,'Tag'),'CMFOC31Project'),'请在 CMFOC 模型中操作。');
folder=fileparts(get_param(m,'FileName'));
[cfg,schema,values]=CMFOC_Project('config',folder);
stamp=jsondecode(fileread(fullfile(folder,'.cm31',m,'stamp.json')));
if ~stamp.noDrive
    t=timerfindall('Tag',['CM31Lease_' m]);
    assert(isscalar(t) && strcmp(t.Running,'on'),'没有有效的原生续期会话。');
    state=t.UserData;
    assert(state.model==get_param(m,'Handle') && state.id==stamp.id && stamp.native,...
        '模型与本次会话不一致。');
    state=CMFOC_StagePI(state,cfg,schema,values);
    t.UserData=state;
    disp('PI 已排入下一次续期。请在 PARAM_FRAME 核对状态 1、递增序号和实际增益。');
    return
end
fields={'Reference','Gain','Bias','Limit'};
if isfield(cfg,'LoadA'),fields={'Reference','LoadA','BusV'};elseif isfield(cfg,'Motor'),fields={'Reference','LoadNm','IdRef','BusV'};end
assert(stamp.noDrive && isequaln(rmfield(cfg,[fields {'Port'}]),rmfield(stamp.cfg,fields)),...
    '硬件配置或电机对象已改变。请停止并重新构建。');
if isfield(stamp,'schema')||~isempty(values)
    assert(isfield(stamp,'schema')&&isequaln(schema,stamp.schema),'参数名称或上下限变化，请先重新构建。');
end
if ~isempty(values)

    if isempty(seq),seq=0;end
    seq=mod(seq,16777215)+1;
    [frame,keys]=CMFOC_Packet(schema,values,stamp.id,seq);
    set_param([m '/Calibration'],'Value',mat2str(double(frame),17));
    fprintf('请求序号 %d。请核对 PARAM_FRAME 前三项 [1 %d %d]，后续各项如下\n',seq,stamp.id,seq);
    for i=1:numel(keys),fprintf('  %2d    %s = %.8g\n',i+3,keys{i},values(i));end
end
if isfield(cfg,'LoadA'),fields={'Reference','LoadA'};end
for i=1:numel(fields)
    name=fields{i};
    if strcmp(name,'LoadA'),cfg.LoadA=double(single(cfg.LoadA));end
    set_param([m '/' name],'Value',sprintf('%.17g',cfg.(name)));
end
disp('顶层给定已分别请求，请在 BOARD_FRAME 检查反馈。');
end
