function p=CMFOC_Param(value,low,high)
% 在独立工程的 PreRUN.m 中定义，例如 Tune_Kp = CMFOC_Param(0.2,0,1);
for x={value,low,high}
    validateattributes(x{1},{'single','double'},{'real','finite','scalar','>=',-realmax('single'),'<=',realmax('single')});
end
assert(low<high && single(low)<single(high) && value>=low && value<=high,'参数值超出范围或上下限无效。');
p=Simulink.Parameter(single(value));
p.DataType='single';p.Min=double(single(low));p.Max=double(single(high));
p.CoderInfo.StorageClass='ExportedGlobal';
end
