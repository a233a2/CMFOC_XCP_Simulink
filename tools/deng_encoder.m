function feedback=deng_encoder(z,FOC)
% AS5600 12 位单圈。跨零取最短差，按更新间隔测速，采样之间外推电角度。
persistent last prev age rpm
if isempty(last),last=single(0);prev=last;age=last;rpm=last;end
age=age+1;dt=single(FOC.Timing.Fast);dir=single(FOC.Encoder.Direction);
if z(6)~=last && z(6)>0
    if last~=0
        delta=mod(z(4)-prev+2048,4096)-2048;
        period=age*dt;
        measured=dir*delta*single(60/4096)/period;
        rpm=rpm+(measured-rpm)*period/(period+single(FOC.Encoder.FilterMs)*single(.001));
    end
    last=z(6);prev=z(4);age=single(0);
end
theta=dir*(prev-single(FOC.Encoder.ZeroCount))*single(2*pi/4096)+rpm*single(2*pi/60)*dt*age;
theta=mod(theta*single(FOC.PolePairs)+single(pi),single(2*pi))-single(pi);
feedback=[z;theta;rpm;age*dt*1000];
end
