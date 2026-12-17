function validate_fast
% 只运行平均值对象。2 A 按电机磁链估计等效负载，实机仍由 M2 电流闭环加载。
m='CM31_M1_XCP';
assert(~bdIsLoaded(m));
load_system(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))),'Examples','SMO',[m '.slx']));
cleanup=onCleanup(@()close_system(m,0));
cm31_mode('normal');
set_param(m,'StopTime','6');
set_param([m '/离线闭环/给定 rpm'],'Before','1200','After','1200');
cfg=CMFOC_Config('SMO');
set_param([m '/离线闭环/负载 Nm'],'Time','4.5','After',num2str(3*cfg.PolePairs*cfg.Flux));
o=sim(m);s=o.logsout.get('Rpm').Values;i=o.logsout.get('Ia').Values;
v=mean(s.Data(s.Time>5.7));pk=max(abs(i.Data(:)));
fprintf('1200 sim end %.2f rpm, peak %.2f rpm, peak ia %.3f A\n',v,max(s.Data(:)),pk);
assert(abs(v-1200)<6 && max(s.Data(:))<1275 && pk<cfg.FastTripA);
end
