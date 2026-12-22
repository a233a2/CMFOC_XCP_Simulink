function c=CMFOC_AxisConfig(c,b)
% 将旧例程入口与通用 ABZ 入口转换为同一个已验证的目标配置。
legacy=isfield(c,'KincoBench')||isfield(c,'KincoDrive')||isfield(c,'KincoNative');
if legacy
    assert(~isfield(c,'Target')||strcmp(c.Target,'Virtual'),'旧台架设置与新 Target 互斥。');
    c.ABZ=c.KincoBench;c.Drive=c.KincoDrive;
    c.NativeDrive=isfield(c,'KincoNative') && isequal(c.KincoNative,true);
else
    if ~isfield(c,'Target'),c.Target='Virtual';end
    assert(ischar(c.Target)&&any(strcmp(c.Target,{'Virtual','AS5600Read','ABZRead','ABZDrive'})),'Target 无效。');
    c.ABZ=ismember(c.Target,{'ABZRead','ABZDrive'});c.Drive=strcmp(c.Target,'ABZDrive');c.NativeDrive=c.Drive;
end
for key={'ABZ','Drive','NativeDrive'}
    v=c.(key{1});assert(islogical(v)&&isscalar(v));
end
assert((~c.Drive||c.ABZ)&&(~c.NativeDrive||c.Drive));
c.SensorRead=~legacy && ismember(c.Target,{'AS5600Read','ABZRead'});
if ~isfield(c,'PiPercent'),c.PiPercent=0;end
validateattributes(c.PiPercent,{'double'},{'scalar','real','integer','>=',0,'<=',10});
assert(c.PiPercent==0 || (~legacy && c.NativeDrive),'PiPercent 仅供原生 ABZDrive 使用。');
if ~c.ABZ,return,end
f=c.Motor;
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
assert(p.AlignA>=.1 && p.AlignA<=.7 && p.AlignA<p.TripA && p.TripA<=min(1,f.Protect.PhaseTripA));
assert(p.SingleRpm>=10 && p.SingleRpm<=min(30,f.MaxRpm) && p.PairMin>=180 && p.PairMin<=p.PairMax && p.PairMax<=min(300,f.MaxRpm));
assert(p.LoadMax<=min([.2 f.M2.IqMax p.TripA]) && p.SingleMs>=3000 && p.SingleMs<=5500 && p.PairMs>=4000 && p.PairMs<=10000);
if c.Drive
    assert(c.Reference==p.SingleRpm && c.LoadA==0,'实机初值需为单轴给定和零负载。');
end
if nargin<2,return,end
v=[f.Counts f.M2.Counts f.PolePairs f.M2.PolePairs f.Coupled p.AlignA p.TripA p.SingleRpm p.PairMin p.PairMax p.LoadMax floor(p.SingleMs) floor(p.PairMs)];
keys={'CPR','CPR2','PP','PP2','PAIR_ALLOWED','CM31_ALIGNA','CM31_TRIPA','SINGLE_RPM','PAIR_MIN','CM31_MAXRPM','LOAD_MAX','CM31_TRIALMS','PAIR_MS'};
lines="#pragma once";
for j=1:numel(v)
    if ismember(j,6:11),val=sprintf('%.9ef',v(j));else,val=sprintf('%d',v(j));end
    lines(end+1)=string(sprintf('#define %s %s',keys{j},val));
end
writelines(lines,fullfile(b,'axis_config.h'));
end
