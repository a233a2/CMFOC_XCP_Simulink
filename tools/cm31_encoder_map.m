function map=cm31_encoder_map(map,cfg,n)
% 四列顺序固定，角度均为机械角。ABZ 上电参考，AS5600 绝对角。
assert(n+numel(map)+4<=24,'双路编码器需预留 4 个槽，请减少记录点。');
kind='AS5600';
if cfg.ABZ,kind='ABZ';end
names=CMFOC_EncoderNames(kind);
for j=1:4
    label=names{j};
    assert(isempty(map)||~ismember(label,{map.name}),'编码器记录名重复。');
    map(end+1)=struct('name',label,'source',kind,'port',j,'column',4+n+numel(map),...
        'field',sprintf('Sensor%d',j),'task','Encoder');
end
end
