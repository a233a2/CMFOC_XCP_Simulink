function [a,b,rpm]=dual_plant(u,v,run1,run2,FOC)
% 两台 dq 平均值 PMSM，M2 的转矩通过同一机械轴作用于 M1。断开逆变器后相电流归零。
persistent d q h k w th
if isempty(w),w=single(0);th=w;d=w;q=w;h=w;k=w;end
dt=single(FOC.Timing.Fast);bus=single(FOC.BusV);
if run1==0,d=single(0);q=d;end
if run2==0,h=single(0);k=h;end
[a,d,q,t1]=motor(d,q,w,th,u,bus,dt,FOC);
[b,h,k,t2]=motor(h,k,w,th,v,bus,dt,FOC.M2);
rpm=w*single(60/(2*pi));
j=single(FOC.Inertia);drag=single(FOC.Drag);
if FOC.Coupled
    j=j+single(FOC.M2.Inertia);drag=drag+single(FOC.M2.Drag);
else
    t2=single(0);b=[single(0);single(0);bus;single(0)];
end
w=w+dt*(t1+t2-drag*w)/j;
th=mod(th+w*dt,single(2*pi));
end
function [y,d,q,torque]=motor(d,q,w,th,u,bus,dt,f)
p=single(f.PolePairs);psi=single(f.Flux);ld=single(f.Ld);lq=single(f.Lq);r=single(f.Rs);
c=cos(p*th);s=sin(p*th);
ia=c*d-s*q;ib=-ia/2+single(sqrt(3)/2)*(s*d+c*q);
step=single(2*pi/f.Counts);
y=[ia;ib;bus;p*round(th/step)*step];
alpha=bus*(2*u(1)-u(2)-u(3))/3;
beta=bus*(u(2)-u(3))*single(1/sqrt(3));
torque=single(1.5)*p*(psi+(ld-lq)*d)*q;
dn=d+dt/ld*(c*alpha+s*beta-r*d+p*w*lq*q);
q=q+dt/lq*(c*beta-s*alpha-r*q-p*w*(ld*d+psi));d=dn;
end
