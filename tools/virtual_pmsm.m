function [x,speed,ia,command]=virtual_pmsm(duty,tune,FOC)
% 表贴式永磁电机 dq 平均值模型，双机惯量与阻尼合并。电压、电流和转速均为仿真量。
persistent d q theta w
if isempty(d),d=single(0);q=d;theta=d;w=d;end
dt=single(FOC.Timing.Fast);pp=single(FOC.PolePairs);psi=single(FOC.Flux);
ld=single(FOC.Ld);lq=single(FOC.Lq);rs=single(FOC.Rs);
rpm=min(max(tune(1),single(0)),single(1200));
loadNm=min(max(tune(2),single(0)),single(0.08));
idref=min(max(tune(3),single(-0.5)),single(0.5));
bus=min(max(tune(4),single(12)),single(36));
c=cos(theta);s=sin(theta);
ia=c*d-s*q;
ib=-ia/2+single(sqrt(3)/2)*(s*d+c*q);
speed=w*single(60/(2*pi));
command=[rpm;loadNm;bus];
x=[ia;ib;bus;theta;speed;rpm;idref;single(1);single(1)];
alpha=bus*(2*duty(1)-duty(2)-duty(3))/3;
beta=bus*(duty(2)-duty(3))*single(1/sqrt(3));
we=pp*w;
te=single(1.5)*pp*(psi+(ld-lq)*d)*q;
dn=d+dt/ld*(c*alpha+s*beta-rs*d+we*lq*q);
q=q+dt/lq*(c*beta-s*alpha-rs*q-we*(ld*d+psi));
d=dn;
w=w+dt/single(FOC.Inertia)*(te-single(FOC.Drag)*w-loadNm);
theta=mod(theta+dt*we+single(pi),single(2*pi))-single(pi);
end
