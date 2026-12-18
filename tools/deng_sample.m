function z=deng_sample(duty,tune,FOC)
% Normal 计算单电机。目标端读 ADC 与 J5，只把占空比留在 RAM，绝不写入定时器。
if coder.target('Rtw')
    coder.cinclude('cm31_io.h');
    coder.cinclude('cm31_as5600.h');
    phys=zeros(3,1,'single');word=uint32(0);
    coder.ceval('cm31_adc',uint8(1),coder.wref(phys));
    word=coder.ceval('cm31_m1_sample',duty(1),duty(2),duty(3));
    z=[phys;single(bitand(word,uint32(4095)));single(bitand(bitshift(word,-16),uint32(255)));single(bitshift(word,-24))];
    return
end
persistent d q angle w ticks raw seq
if isempty(d)
    d=single(0);q=d;angle=d;w=d;raw=d;seq=d;ticks=uint32(0);
end
dt=single(FOC.Timing.Fast);pp=single(FOC.PolePairs);psi=single(FOC.Flux);
ld=single(FOC.Ld);lq=single(FOC.Lq);rs=single(FOC.Rs);bus=tune(4);
if mod(ticks,uint32(20))==0
    raw=mod(round(angle*single(4096/(2*pi))),single(4096));seq=mod(seq,single(255))+1;
end
t=single(ticks)*dt;ticks=ticks+1;
rise=single(FOC.LoadRiseMs)*single(.001);
on=single(FOC.LoadStart);off=single(FOC.LoadEnd);
if rise>0
    fraction=min(max((t-on)/rise,0),1)-min(max((t-off)/rise,0),1);
else
    fraction=single(t>=on && t<off);
end
loadNm=max(tune(2),single(0))*fraction;
c=cos(angle*pp);s=sin(angle*pp);
ia=c*d-s*q;ib=-ia/2+single(sqrt(3)/2)*(s*d+c*q);
z=[ia;ib;bus;raw;single(32);seq];
alpha=bus*(2*duty(1)-duty(2)-duty(3))/3;
beta=bus*(duty(2)-duty(3))*single(1/sqrt(3));
we=pp*w;te=single(1.5)*pp*(psi+(ld-lq)*d)*q;
dn=d+dt/ld*(c*alpha+s*beta-rs*d+we*lq*q);
q=q+dt/lq*(c*beta-s*alpha-rs*q-we*(ld*d+psi));d=dn;
w=w+dt/single(FOC.Inertia)*(te-single(FOC.Drag)*w-loadNm*tanh(w*single(2)));
angle=mod(angle+dt*w,single(2*pi));
end
