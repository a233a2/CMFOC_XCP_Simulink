function [count,index]=ABZ(channel,simCount,simZ,selected)
if selected~=0,channel=selected;end
% 不经 single 转换，保留带符号四倍频计数和 Z 脉冲累计值的精度。
count=int32(0);
index=uint32(0);
if coder.target('Rtw')
    coder.cinclude('cm31_io.h');
    count=coder.ceval('cm31_count',uint8(channel));
    index=coder.ceval('cm31_index',uint8(channel));
elseif channel==1 || channel==2
    count=int32(simCount);
    index=uint32(simZ);
end
end
