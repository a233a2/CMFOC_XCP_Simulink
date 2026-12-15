function rpm=validate_normal
% R2024b 离线回归。1 s 切换转速，2 s 加载，三个窗口各取末 0.2 s。
m='CM31_M1_XCP';
assert(~bdIsLoaded(m),'请先保存并关闭 Normal 模型');
folder=fileparts(mfilename('fullpath'));
load_system(fullfile(folder,[m '.slx']));
cleanup=onCleanup(@() close_system(m,0));
cm31_mode('normal');
out=sim(m);
s=out.logsout.get('Rpm').Values;
rpm=zeros(1,3);
for k=1:3
    rpm(k)=mean(s.Data(s.Time>k-0.2 & s.Time<k));
end
fprintf('Normal rpm %.4f / %.4f / %.4f\n',rpm);
assert(all(abs(rpm-[30 60 60])<0.1),'稳态转速未通过');
ia=out.logsout.get('Ia').Values;
assert(min(ia.Data(:))<0 && max(ia.Data(:))>0,'缺失相电流半周');
end
