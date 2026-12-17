function CMFOC_Gains(model,cfg)
% 只修改临时的 ERT 副本。两个算法各自拥有独立的速度 PI 存储。
blocks=find_system(model,'BlockType','Gain');
for field={'Kp','Ki'}
    name=field{1};
    hit=blocks(cellfun(@(b)contains(get_param(b,'Gain'),['FOC.Speed.' name]),blocks));
    assert(isscalar(hit),'速度 PI 结构变化，请检查增益映射。');
    symbol=[model '_' name];
    value=cfg.Speed.(name);
    if strcmp(name,'Ki'),value=value*cfg.Timing.Speed;end
    param=Simulink.Parameter(single(value));
    param.CoderInfo.StorageClass='ExportedGlobal';
    assignin('base',symbol,param);
    set_param(hit{1},'Gain',symbol);
end
end
