function [r,load,run,brake,code]=dual_enable(cmd,a,b,rpm,FOC)
% 两个开关独立操作，M1 关闭或台架未联轴时禁止加载。保护锁存至本次仿真结束。
persistent ref iq fault overload stall
if isempty(ref),ref=single(0);iq=ref;fault=ref;overload=ref;stall=ref;end
dt=single(FOC.Timing.Fast);p=FOC.Protect;
peak=max(abs([a(1);a(2);a(1)+a(2);b(1);b(2);b(1)+b(2)]));
i1=a(1)^2+(a(1)+2*a(2))^2/3;i2=b(1)^2+(b(1)+2*b(2))^2/3;
if max(i1,i2)>=single(p.OverloadA)^2,overload=overload+1;else,overload=single(0);end
if abs(rpm)<single(p.StallRpm)&&ref>single(p.StallRpm)&&i1>=single(p.StallA)^2
    stall=stall+1;
else
    stall=single(0);
end
if fault==0
    if any(~isfinite(cmd))||any(~isfinite(a))||any(~isfinite(b))||~isfinite(rpm),fault=single(7);
    elseif peak>=single(p.PhaseTripA),fault=single(1);
    elseif overload>=round(single(p.OverloadMs)/(1000*dt)),fault=single(2);
    elseif stall>=round(single(p.StallMs)/(1000*dt)),fault=single(3);
    elseif abs(rpm)>=single(p.SpeedTripRpm),fault=single(4);
    elseif a(3)<=single(p.BusMinV)||a(3)>=single(p.BusMaxV),fault=single(5);
    end
end
run=single(cmd(1)==1 && fault==0);
step=single(FOC.Ramp)*dt;
ref=ref+min(max(min(max(cmd(2),0),single(FOC.MaxRpm))-ref,-step),step);
if run==0,ref=single(0);end
brake=single(run==1 && cmd(3)==1 && FOC.Coupled && ref>0 && rpm>0);
step=single(FOC.LoadRamp)*dt;
target=-min(max(cmd(4),0),single(FOC.M2.IqMax))*min(max(rpm/30,0),1);
iq=iq+min(max(target-iq,-step),step);
if brake==0,iq=single(0);end
r=ref;load=iq;code=fault;
end
