function CMFOC_CheckM1(cfg)
% 在仿真、构建及在线参数读取时统一校验。独立项目上限不替代硬件保护。
f=cfg.Motor;p=f.Protect;s=f.Speed;e=f.Encoder;
assert(cfg.Axis==1 && cfg.FastHz==20000 && cfg.PwmHz==20000 && f.Timing.Speed==.001 && f.Timing.Fast==1/20000);
for item={p,s,e,f.Start,f.Current,rmfield(f,{'Protect','Speed','Encoder','Timing','Start','Current'})}
    values=struct2cell(item{1});
    for k=1:numel(values),validateattributes(values{k},{'double'},{'finite','scalar','real'});end
end
assert(min([f.Rs f.Ld f.Lq f.Flux f.Inertia f.PolePairs])>0 && f.Drag>=0 && fix(f.PolePairs)==f.PolePairs);
assert(ismember(e.Direction,[-1 1]) && e.ZeroCount==fix(e.ZeroCount) && e.ZeroCount>=0 && e.ZeroCount<4096 && e.FilterMs>0,'编码器配置无效。');
assert(s.IqMax>0 && abs(cfg.IdRef)<=f.Current.IdMax && hypot(s.IqMax,f.Current.IdMax)<p.OverloadA && p.OverloadA<p.PhaseTripA && p.PhaseTripA<=3,...
    '请保留电流余量：最大 dq 合成电流 < 持续过载 < 瞬时保护 ≤ 3 A。');
assert(s.IntegralMin>=-s.IqMax && s.IntegralMin<=0 && s.IntegralMax>=0 && s.IntegralMax<=s.IqMax && abs(s.IqFeedforward)<=s.IqMax);
assert(p.StallA>0 && p.StallA<=s.IqMax && p.StallRpm>0 && p.StallRpm<f.Start.MaxRpm);
assert(p.OverloadMs>=.05 && p.StallMs>=.05 && p.EncoderTimeoutMs>1 && p.EncoderTimeoutMs<=20,'保护时间无效。');
assert(cfg.Reference>=0 && cfg.Reference<=f.Start.MaxRpm && f.Start.MaxRpm<p.SpeedTripRpm && f.Start.RampRpmPerSec>0);
assert(p.BusMinV>0 && p.BusMinV<cfg.BusV && cfg.BusV<p.BusMaxV && p.BusMaxV<=26,'母线保护范围无效。');
assert(f.Current.MaxDutySpread>0 && f.Current.MaxDutySpread<=.75 && f.Current.VoltageLimit>0);
assert(f.LoadRiseMs>=0 && f.LoadRiseMs<=1000*(f.LoadEnd-f.LoadStart) && f.LoadStart>=0 && f.LoadEnd>f.LoadStart && cfg.LoadNm>=0);
end
