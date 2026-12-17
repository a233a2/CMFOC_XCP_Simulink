function accepted=PWM(channel,duty,selected)
if selected~=0,channel=selected;end
% 写比较值，不使能桥臂。仿真输出只表示通道和占空比合法。
accepted=uint8(0);
if coder.target('Rtw')
    coder.cinclude('cm31_io.h');
    accepted=coder.ceval('cm31_pwm',uint8(channel),single(duty(1)),single(duty(2)),single(duty(3)));
elseif (channel==1 || channel==2) && all(duty(:)>=single(.124) & duty(:)<=single(.876))
    accepted=uint8(1);
end
end
