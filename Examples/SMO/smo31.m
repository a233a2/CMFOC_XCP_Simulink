function [out,rpm]=smo31(u,duty,FOC)
% 仅正转。输入4在定位时为外加磁场角，输入5为强拖子系统的切换请求。
persistent ih e ang w eq prev
if isempty(w)
    eq=single(0); prev=single([0;0]); ih=single([0;0]); e=ih; ang=single(0); w=ang;
end
ts=single(FOC.Timing.Fast);
k=single(2*pi*FOC.PolePairs/60);
out=reshape(u,9,1);
out(5)=0;
if u(8)<0.5
    eq=single(0); prev=[u(1);(u(1)+2*u(2))*single(0.57735027)];
    ang=u(4); w=single(0); e(:)=0; ih(:)=0;
    rpm=single(0); return
end
% 由上一拍占空比和母线电压重构静止坐标系电压
i=[u(1);(u(1)+2*u(2))*single(0.57735027)];
v=u(3)*[(2*duty(1)-duty(2)-duty(3))/3;(duty(2)-duty(3))*single(0.57735027)];
% 边界层滑模注入，连续饱和抑制抖振
z=single(FOC.SmoGain)*max(-1,min(1,(ih-i)/single(FOC.SmoBand)));
ih=ih+ts/single(FOC.Lq)*(v-single(FOC.Rs)*ih-z);
e=e+single(FOC.SmoFilter)*ts*(z-e);
% 归一化反电势锁相，补偿反电势滤波相移
err=-(e(1)*cos(ang)+e(2)*sin(ang))/max(single(0.42),sqrt(e(1)^2+e(2)^2));
wn=single(FOC.SmoPLL);
w=min(single(415),max(single(0),w+ts*wn*wn*err));
ang=ang+ts*(w+single(1.6)*wn*err);
if ang>pi,ang=ang-single(2*pi);elseif ang< -pi,ang=ang+single(2*pi);end
rpm=w/k;
out(5)=rpm;
if u(5)<0.5
    % 强拖阻尼。把反电势投影到强拖 q 轴，避免低速 PLL 尖峰直接进入角度。
    emf=v-single(FOC.Rs)*i-single(FOC.Lq)/ts*(i-prev);
    prev=i;
    q=-sin(u(4))*emf(1)+cos(u(4))*emf(2);
    eq=eq+ts/(ts+single(FOC.IfFilter))*(q-eq);
    slip=eq/(single(FOC.Flux)*k)-u(6);
    limit=single(FOC.IfPhaseMax);
    % 转子超前时回退磁场，滞后时前移。保留原积分轨迹，修正不累积。
    out(4)=u(4)-max(-limit,min(limit,single(FOC.IfDamp)*slip));
    out(8)=0;
else
    out(4)=ang+atan(w/single(FOC.SmoFilter))+w*single(0.00010);
    % 高速给负 Id 降低等效磁链，给 q 轴电压留出余量
    out(7)=-single(FOC.WeakA)*max(0,min(1,(u(6)-1050)/150));
end
end
