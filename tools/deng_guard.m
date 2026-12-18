function [x,diag]=deng_guard(z,tune,FOC)
% 先判断三相瞬时峰值，再分别累计持续过载和堵转。故障锁存到本次运行结束。
persistent fault over stall ref
if isempty(fault),fault=single(0);over=fault;stall=fault;ref=fault;end
p=FOC.Protect;dt=single(FOC.Timing.Fast);bus=z(3);speed=z(8);
peak=max(abs([z(1);z(2);z(1)+z(2)]));
amp2=z(1)^2+(z(1)+2*z(2))^2/3;
if amp2>=single(p.OverloadA)^2,over=over+1;else,over=single(0);end
if abs(speed)<single(p.StallRpm) && ref>single(p.StallRpm) && amp2>=single(p.StallA)^2
    stall=stall+1;
else
    stall=single(0);
end
if fault==0
    if any(~isfinite(z)) || any(~isfinite(tune)),fault=single(7);
    elseif peak>=single(p.PhaseTripA),fault=single(1);
    elseif over>=round(single(p.OverloadMs)/(1000*dt)),fault=single(2);
    elseif stall>=round(single(p.StallMs)/(1000*dt)),fault=single(3);
    elseif abs(speed)>=single(p.SpeedTripRpm),fault=single(4);
    elseif bus<=single(p.BusMinV) || bus>=single(p.BusMaxV),fault=single(5);
    elseif (z(6)>0 && z(5)~=32) || z(9)>=single(p.EncoderTimeoutMs),fault=single(6);
    end
end
run=single(fault==0 && z(6)>0);
step=single(FOC.Start.RampRpmPerSec)*dt;
target=min(max(tune(1),single(0)),single(FOC.Start.MaxRpm));
ref=ref+min(max(target-ref,-step),step);
idref=min(max(tune(3),-single(FOC.Current.IdMax)),single(FOC.Current.IdMax));
if run==0
    ref=single(0);idref=single(0);
    x=zeros(9,1,'single');x(3)=single(24);
else
    x=[z(1);z(2);bus;z(7);speed;ref;idref;run;run];
end
diag=[speed;z(1);z(4);fault;bus];
end
