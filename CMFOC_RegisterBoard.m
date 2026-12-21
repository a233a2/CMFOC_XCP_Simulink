function board=CMFOC_RegisterBoard(port,native,m)
% 两代模型的 XCP 栈不同。仅在会话内切换，始终保留同一个板卡名称。
board=target.get('Board','CMFOC31');
if ~isempty(board)
    assert(isscalar(board),'CMFOC31 注册重复，请重新启动 MATLAB。');
    if (~isempty(board.CommunicationProtocolStacks))==native,return,end
    models=find_system('SearchDepth',0,'Type','block_diagram','BlockDiagramType','model');
    for i=1:numel(models)
        other=models{i};
        assert(strcmp(other,m)||~strcmp(get_param(other,'HardwareBoard'),'CMFOC31'),...
            '请先关闭另一代 CMFOC31 模型 %s，再切换板卡通信配置。',other);
    end
    target.remove(board,'SuppressOutput',true);
end
if native
    board=CMFOC_Native(port);
else
    board=target.create('Board','Name','CMFOC31',...
        'Processors',target.get('Processor','ARM Compatible-ARM Cortex-M'));
end
target.add(board,'SuppressOutput',true);
end
