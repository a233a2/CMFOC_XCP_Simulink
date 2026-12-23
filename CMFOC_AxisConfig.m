function c=CMFOC_AxisConfig(c,b)
% 将旧例程入口与通用 ABZ 入口转换为同一个已验证的目标配置。
legacy=isfield(c,'KincoBench')||isfield(c,'KincoDrive')||isfield(c,'KincoNative');
c.ASDrive=false;
if ~isfield(c,'Continuous'),c.Continuous=false;end
assert(islogical(c.Continuous)&&isscalar(c.Continuous));
if legacy
    assert(~isfield(c,'Target')||strcmp(c.Target,'Virtual'),'旧台架设置与新 Target 互斥。');
    c.ABZ=c.KincoBench;c.Drive=c.KincoDrive;
    c.NativeDrive=isfield(c,'KincoNative') && isequal(c.KincoNative,true);
else
    if ~isfield(c,'Target'),c.Target='Virtual';end
    assert(ischar(c.Target)&&any(strcmp(c.Target,{'Virtual','AS5600Read','AS5600Drive','ABZRead','ABZDrive'})),'Target 无效。');
    c.ASDrive=strcmp(c.Target,'AS5600Drive');
    c.ABZ=ismember(c.Target,{'ABZRead','ABZDrive'});c.Drive=c.ASDrive||strcmp(c.Target,'ABZDrive');c.NativeDrive=c.Drive;
end
for key={'ABZ','Drive','NativeDrive'}
    v=c.(key{1});assert(islogical(v)&&isscalar(v));
end
c.AxisControl=c.ABZ||c.ASDrive;
assert((~c.Drive||c.AxisControl)&&(~c.NativeDrive||c.Drive));
assert(~c.Continuous||(~legacy && c.NativeDrive),'连续模式仅允许原生驱动。');
c.SensorRead=~legacy && ismember(c.Target,{'AS5600Read','ABZRead'});
if ~isfield(c,'PiPercent'),c.PiPercent=0;end
validateattributes(c.PiPercent,{'double'},{'scalar','real','integer','>=',0,'<=',10});
assert(c.PiPercent==0 || (~legacy && c.NativeDrive && c.ABZ),'PiPercent 仅供原生 ABZDrive 使用。');
if ~c.AxisControl,return,end
f=c.Motor;
if c.ASDrive
    assert(~f.Coupled && f.Counts==4096,'AS5600Drive 仅支持独立 M1、J5、4096 计数，M2 禁驱。');
end
assert(c.Axis==1 && c.FastHz==20000 && c.PwmHz==20000 && c.DeadtimeNs==500);
if legacy
    assert(f.Coupled&&f.Counts==10000&&f.M2.Counts==10000&&f.PolePairs==3&&f.M2.PolePairs==3);
    c.Start=struct('AlignA',.7,'TripA',1,'SingleRpm',30,'PairMin',180,'PairMax',300,'LoadMax',.2,'SingleMs',5500,'PairMs',10000);
end
p=c.Start;
for key={'AlignA','TripA','SingleRpm','PairMin','PairMax','LoadMax','SingleMs','PairMs'}
    validateattributes(p.(key{1}),{'double'},{'scalar','real','positive','finite'});
end
for a={f,f.M2}
    x=a{1};
    validateattributes(x.Counts,{'double'},{'integer','>=',64,'<=',1000000});
    validateattributes(x.PolePairs,{'double'},{'integer','>=',1,'<=',64});
    assert(x.Counts>=64*x.PolePairs,'编码器分辨率不足。');
end
if c.ASDrive
    assert(p.AlignA>=.02 && p.AlignA<=.05 && p.SingleMs>=4000,'J5 独立轴定位需 0.02~0.05 A，限时至少 4000 ms。');
else
    assert(p.AlignA>=.1 && p.AlignA<=.7);
end
assert(p.AlignA<p.TripA && p.TripA<=min(1,f.Protect.PhaseTripA));
assert(p.SingleRpm>=10 && p.SingleRpm<=min(30,f.MaxRpm) && p.PairMin>=180 && p.PairMin<=p.PairMax && p.PairMax<=min(300,f.MaxRpm));
assert(p.LoadMax<=min([.2 f.M2.IqMax p.TripA]) && p.SingleMs>=3000 && p.SingleMs<=5500 && p.PairMs>=4000 && p.PairMs<=10000);
if c.Drive
    assert(c.Reference==p.SingleRpm && c.LoadA==0,'实机初值需为单轴给定和零负载。');
end
if nargin<2,return,end
v=[f.Counts f.M2.Counts f.PolePairs f.M2.PolePairs f.Coupled p.AlignA p.TripA p.SingleRpm p.PairMin p.PairMax p.LoadMax floor(p.SingleMs) floor(p.PairMs)];
keys={'CPR','CPR2','PP','PP2','PAIR_ALLOWED','CM31_ALIGNA','CM31_TRIPA','SINGLE_RPM','PAIR_MIN','CM31_MAXRPM','LOAD_MAX','CM31_TRIALMS','PAIR_MS'};
lines="#pragma once";
lines(end+1)=sprintf('#define CM31_CONTINUOUS %d',c.Continuous);
for j=1:numel(v)
    if ismember(j,6:11),val=sprintf('%.9ef',v(j));else,val=sprintf('%d',v(j));end
    lines(end+1)=string(sprintf('#define %s %s',keys{j},val));
end
writelines(lines,fullfile(b,'axis_config.h'));
end
