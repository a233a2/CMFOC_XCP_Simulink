function deng_guard_smoke
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))),'tools'));
DengDefaults
z=single([0;0;24;0;32;1;0;0;0]);u=single([300;0;0;24]);
for row=[1 3 1;8 -1100 4;3 18 5;3 26 5;5 64 6;9 5 6;4 NaN 7]'
    clear deng_guard
    bad=z;bad(row(1))=row(2);
    [x,d]=deng_guard(bad,u,FOC);assert(d(4)==row(3)&&x(9)==0);
    [~,d]=deng_guard(z,u,FOC);assert(d(4)==row(3));
end
clear deng_guard
bad=z;bad(1:2)=1.51;[~,d]=deng_guard(bad,u,FOC);assert(d(4)==1);
clear deng_guard
bad(1:2)=[1.4;-.7];bad(8)=200;
for i=1:1599,[~,d]=deng_guard(bad,u,FOC);assert(d(4)==0);end
[~,d]=deng_guard(bad,u,FOC);assert(d(4)==2);
clear deng_guard
bad=z;bad(1:2)=[.9;-.45];
for i=1:8000,[~,d]=deng_guard(bad,u,FOC);end
assert(d(4)==3);
clear deng_guard
cfg.Motor.Protect.PhaseTripA=1.5;CMFOC_CheckM1(cfg);
bad(1:2)=[1.5;-.75];[~,d]=deng_guard(bad,u,cfg.Motor);assert(d(4)==1);
cfg.Motor.Protect.PhaseTripA=3.1;
rejected=false;try,CMFOC_CheckM1(cfg);catch,rejected=true;end
assert(rejected);
clear deng_encoder
z(4)=4095;
for i=1:20,deng_encoder(z(1:6),FOC);end
z(4)=1;z(6)=2;y=deng_encoder(z(1:6),FOC);assert(y(8)>0 && y(8)<30);
disp('DENG GUARD PASS');
end
