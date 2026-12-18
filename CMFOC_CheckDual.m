function CMFOC_CheckDual(cfg,motor)
assert(any(strcmpi(motor,{'DengFOC2208','Kinco200W','Custom'})),'请选择电机或使用 Custom。');
f=cfg.Motor;p=f.Protect;
assert(islogical(f.Coupled)&&isscalar(f.Coupled)&&cfg.Axis==1&&cfg.FastHz==20000&&cfg.PwmHz==20000&&f.Timing.Speed==.001&&f.Timing.Fast==1/20000);
for a={f,f.M2}
    x=a{1};
    validateattributes([x.PolePairs x.Counts],{'double'},{'integer','positive','finite'});
    validateattributes([x.Rs x.Ld x.Lq x.Flux x.Inertia x.Current.VoltageLimit x.Current.MaxDutySpread],{'double'},{'positive','finite'});
    assert(x.Drag>=0&&isfinite(x.Drag)&&x.Current.MaxDutySpread<=1&&x.Rs*f.Timing.Fast<min(x.Ld,x.Lq),'电机参数或离散步长无效。');
end
validateattributes([cell2mat(struct2cell(p))' f.MaxRpm f.Ramp f.LoadRamp f.Speed.IqMax f.M2.IqMax],{'double'},{'finite','positive'});
assert(cfg.LoadA>=0&&cfg.LoadA<=f.M2.IqMax&&cfg.Reference>=0&&cfg.Reference<=f.MaxRpm&&f.MaxRpm<p.SpeedTripRpm);
assert(f.BusV>p.BusMinV&&f.BusV<p.BusMaxV&&p.StallA<=f.Speed.IqMax&&p.StallRpm<f.MaxRpm);
assert(max(f.Speed.IqMax,f.M2.IqMax)<p.OverloadA&&p.OverloadA<p.PhaseTripA&&min(p.StallMs,p.OverloadMs)>=.05,'检查两轴电流限幅、过载和瞬时保护。');
end
