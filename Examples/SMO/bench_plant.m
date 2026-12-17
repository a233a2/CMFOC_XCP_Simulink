function [x,speed,ia]=bench_plant(duty,target,loadNm,FOC)
% 离线平均值对象。假设两台转子刚性连接，M2 不施加主动转矩。
persistent d q angle w ramp
if isempty(d)
    ramp=0; d=0; q=0; angle=0; w=0;
end
dt=FOC.Timing.Fast;
c=cos(angle); s=sin(angle);
ia=c*d-s*q;
ib=-ia/2+sqrt(3)/2*(s*d+c*q);
speed=w*60/(2*pi);
persistent rampCmd torqueCmd
if isempty(rampCmd),rampCmd=0;torqueCmd=0;end
if target>600
    rampCmd=min(double(target),rampCmd+dt*340);
    torqueCmd=min(double(loadNm),torqueCmd+dt*4*1.5*FOC.PolePairs*FOC.Flux);
    loadNm=torqueCmd;
else
    rampCmd=double(target);
end
ramp=rampCmd;
x=single([ia;ib;24;0;0;ramp;0;1;1]);
p=double(duty(:));
alpha=8*(2*p(1)-p(2)-p(3));
beta=24*(p(2)-p(3))/sqrt(3);
vd=c*alpha+s*beta;
vq=c*beta-s*alpha;
we=FOC.PolePairs*w;
te=1.5*FOC.PolePairs*(FOC.Flux+(FOC.Ld-FOC.Lq)*d)*q;
next=d+dt/FOC.Ld*(vd-FOC.Rs*d+we*FOC.Lq*q);
q=q+dt/FOC.Lq*(vq-FOC.Rs*q-we*(FOC.Ld*d+FOC.Flux));
d=next;
w=w+dt/FOC.Inertia*(te-FOC.Drag*w-loadNm);
angle=mod(angle+dt*we+pi,2*pi)-pi;
end
