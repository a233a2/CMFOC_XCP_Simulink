function [out,rpm]=smo31(u,duty,FOC)
% 仅正转。输入4在定位时为外加磁场角，输入5为强拖子系统的切换请求。
persistent ih e ang w
if isempty(w)
    ih=single([0;0]); e=ih; ang=single(0); w=ang;
end
ts=single(FOC.Timing.Fast);
k=single(2*pi*FOC.PolePairs/60);
out=reshape(u,9,1);
out(5)=0;
if u(8)<0.5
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
w=min(single(245),max(single(0),w+ts*wn*wn*err));
ang=ang+ts*(w+single(1.6)*wn*err);
if ang>pi,ang=ang-single(2*pi);elseif ang< -pi,ang=ang+single(2*pi);end
rpm=w/k;
out(5)=rpm;
if u(5)<0.5
    out(8)=0;
else
    out(4)=ang+w*(1/single(FOC.SmoFilter)+single(0.00010));
    out(7)=0;
end
end
