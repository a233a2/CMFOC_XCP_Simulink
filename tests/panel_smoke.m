function panel_smoke
% 两个完整模型都使用一次仿真角度，确认 AS_FRAME 没有接入 FOC。
m='CM31_M1_XCP';
for p=["ABZ","SMO"]
    CMFOC_Open(p,'normal');
    cleanup=onCleanup(@()close_system(m,0));
    assert(strcmp(get_param([m '/AS Port'],'Value'),'0'));
    set_param([m '/AS Port'],'Value','1');
    result=sim(m,'ReturnWorkspaceOutputs','on');
    values=result.logsout.getElement('AS_FRAME').Values;
    samples=reshape(values.Data,4,[]);
    if size(values.Data,1)==numel(values.Time)
        samples=reshape(values.Data,[],4).';
    end
    assert(all(all(samples==single([1024;90;1;32]))));
    fprintf('%s PANEL PASS %d samples\n',p,numel(values.Time));
    clear cleanup
end
end
