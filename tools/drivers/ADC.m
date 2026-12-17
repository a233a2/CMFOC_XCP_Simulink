function phys=ADC(channel,plant,selected)
if selected~=0,channel=selected;end
% channel 为 uint8 的 1 或 2。仿真给定与实机输出均为 ia、ib [A] 和母线 [V]。
phys=zeros(3,1,'single');
if coder.target('Rtw')
    coder.cinclude('cm31_io.h');
    coder.ceval('cm31_adc',uint8(channel),coder.wref(phys));
elseif channel==1 || channel==2
    phys=reshape(single(plant),3,1);
end
end
