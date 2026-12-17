function state=LED(command,selected)
% PC13 低有效。仅精确的 1 点亮。返回逻辑命令值，不是引脚回读。
state=uint8(command==1 && selected~=0);
if coder.target('Rtw')
    coder.cinclude('cm31_io.h');
    coder.ceval('cm31_led',state);
end
end
