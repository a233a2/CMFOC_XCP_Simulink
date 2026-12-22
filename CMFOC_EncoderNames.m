function names=CMFOC_EncoderNames(source)
% 按记录中的通道识别编码器，允许查看换过配置的旧运行。
if ischar(source)
    if strcmp(source,'ABZ'),unit='原始计数';else,unit='磁场状态';end
    names={['M1 ' source ' 机械角 (deg)'],['M1 ' source ' ' unit],...
        ['M2 ' source ' 机械角 (deg)'],['M2 ' source ' ' unit]};
    return
end
names={};
for kind={'AS5600','ABZ'}
    candidate=CMFOC_EncoderNames(kind{1});
    if all(cellfun(@(n)~isempty(source.getSignalIDsByName(n)),candidate))
        names=candidate;return
    end
end
end
