function state=CMFOC_StagePI(state,cfg,schema,values)
% 只更新本次会话的续期数据。任何校验失败均保留原增益和开关。
assert(cfg.NativeDrive && cfg.PiPercent>0,'当前镜像锁定 PI。构建前在 PreRUN 设定 PiPercent。');
assert(isequaln(cfg,state.cfg) && isequaln(schema,state.schema),...
    '本次仅允许调整 PI 数值。配置、参数名或边界变化需重新构建。');
assert(isa(values,'single') && isequal(size(values),size(state.initial)));
CMFOC_Packet(schema,values,state.id,1);
delta=abs(state.initial).*single(cfg.PiPercent/100);
keys=fieldnames(schema);
for i=1:numel(values)
    assert(values(i)>=state.initial(i)-delta(i) && values(i)<=state.initial(i)+delta(i),...
        '%s 超出编译初值 %.8g 的 ±%d%%，本组未应用。',keys{i},state.initial(i),cfg.PiPercent);
end
state.values=values;
end
