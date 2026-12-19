function dual_foc_smoke
% 在一次性副本中测试。无串口、下载或设备访问。
root=fileparts(fileparts(mfilename('fullpath')));
addpath(root,fullfile(root,'tools'));
m='DualFOC';assert(~bdIsLoaded(m),'请先关闭 DualFOC。');
d=tempname(fullfile(root,'build'));mkdir(d);
src=fullfile(root,'Examples',m);file=fullfile(d,[m '.slx']);pr=fullfile(d,'PreRUN.m');
copyfile(fullfile(src,[m '.slx']),file);copyfile(fullfile(src,'PreRUN.m'),pr);
original=fileread(pr);open_system(file);finish=onCleanup(@()close_system(m,0));
assert(strcmp(get_param(m,'HardwareBoard'),'CMFOC31')&&isempty(target.get('Board','CMFOC31 XCP Diagnostic')));
for i=1:2
    bi=get_param(sprintf('%s/Switch%d',m,i),'Binding');
    assert(strcmp(bi.BlockPath.getBlock(1),sprintf('%s/M%d_Enable',m,i))&&strcmp(bi.ParamName,'Value'));
end
set_param(m,'StopTime','1.6');CMFOC_Project('normal',m);
assert(strcmp(get_param(m,'StopTime'),'1.6'));
% M1、M2、联轴、Kinco
for row=[0 0 0 0;0 1 1 0;1 1 0 0;1 0 1 0;1 1 1 0;1 1 1 1]'
    s=original;
    if row(3),s=strrep(s,'coupled = false','coupled = true');end
    if row(4),s=strrep(s,'''DengFOC2208''','''Kinco200W''');end
    writelines(strtrim(s),pr);
    for i=1:2,set_param(sprintf('%s/M%d_Enable',m,i),'Value',num2str(row(i)));end
    r=sim(m);v=signals(r);
    a=mean(v(end-500:end,:));
    assert(all(isfinite(v),'all')&&all(v(:,8)==0)&&abs(a(2)-300*row(1))<1);
    assert(abs(a(6)+.05*prod(row(1:3)))<.002);
    if ~all(row(1:3)),assert(~any(v(:,5:6),'all'));end
    fprintf('M1 %d M2 %d coupled %d Kinco %d | %.2f rpm | M2 %.4f A\n',row,a(2),a(6));
end
% 在仿真副本中插入定时开关，验证运行中加载、卸载和关机。
writelines(strtrim(strrep(original,'coupled = false','coupled = true')),pr);
for i=1:2
    delete_line(m,sprintf('M%d_Enable/1',i),sprintf('Commands/%d',2*i-1));
    step=sprintf('Test%d',i);
    add_block('simulink/Sources/Step',[m '/' step],'Time',num2str(1.3-.8*(i-1)),...
        'Before',num2str(2-i),'After',num2str(i-1),'SampleTime','0.001','OutDataTypeStr','single');
    add_line(m,[step '/1'],sprintf('Commands/%d',2*i-1));
end
r=sim(m);[v,t]=signals(r);
assert(all(v(t<.49,6)==0)&&abs(mean(v(t>1 & t<1.25,6))+.05)<.002);
assert(all(v(t>1.31,[1 3 5 6 8])==0,'all'));
names=CMFOC_WaveNames;
sets={[1 2],[13 3 7],[5 6 1 2],[4 15]};
for i=1:4
    run=CMFOC_Waves(m,i,false);
    for k=[1:8 13:15]
        sig=run.getSignalsByName(names{k});
        assert(isscalar(sig)&&sig.Checked==ismember(k,sets{i}));
    end
end
disp('DUAL SWITCH AND SDI PASS');
end
function [v,t]=signals(r)
names=CMFOC_WaveNames;v=[];
for k=[1:8 13:15]
    a=r.logsout.getElement(names{k}).Values;
    if isempty(v),t=a.Time;v=zeros(numel(t),8);end
    assert(isequal(a.Time,t));
    if k<=8,v(:,k)=double(a.Data);end
end
end
