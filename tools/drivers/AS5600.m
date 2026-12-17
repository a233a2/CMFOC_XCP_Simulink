function data=AS5600(channel,simAS,selected,offset,revDir)
% status 64 为通信失败，128 为关闭或尚无样本。其余保留传感器状态位。
data=single([0;0;0;128]);
if selected~=0,channel=selected;end

if coder.target('Rtw')
    coder.cinclude('cm31_as5600.h');
    packet=uint32(0);
    packet=coder.ceval('cm31_as5600',uint8(channel));
    raw=single(bitand(packet,uint32(65535)));
    status=single(bitshift(packet,-16));
else
    if channel~=1 && channel~=2,return,end
    raw=single(simAS(1));status=single(simAS(2));
end
if ~(raw>=0 && raw<4096 && raw==floor(raw) && status>=0 && status<=255 && status==floor(status))
    data(4)=64;return
end
data(1)=raw;data(4)=status;
if bitand(uint8(status),uint8(248))~=32,return,end
delta=raw-single(offset);
if revDir~=0,delta=-delta;end
if delta<0,delta=delta+4096;end
data(2)=delta*single(360/4096);data(3)=1;
end
