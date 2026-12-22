function watch_smoke(abz,src)
d=tempname(fullfile(pwd,'build'));mkdir(d);disp(d)
if nargin<2,src=fullfile(pwd,'Examples','DualFOC');end
m='DualFOC';
file=fullfile(d,[m '.slx']);copyfile(fullfile(src,[m '.slx']),file);
s=fileread(fullfile(src,'PreRUN.m'));
if abz,s=[s newline 'cfg.Target=''ABZRead'';'];end
writelines(string(s),fullfile(d,'PreRUN.m'));
open_system(file);guard=onCleanup(@()close_system(m,0));
p=get_param([m '/Offline/Fast/M1 速度环/速度误差'],'PortHandles');
set_param(p.Outport,'DataLogging','on','DataLoggingNameMode','Custom','DataLoggingName','速度误差测试');
save_system(m);CMFOC_Project('native',m);CMFOC_Project('verify',m);
b=fullfile(d,'.cm31',m);token=jsondecode(fileread(fullfile(b,'schema.json')));
assert(numel(token.watch)==4+4*abz && any(strcmp({token.watch.name},'速度误差测试')));
assert(isequal([token.watch.column],14:(17+4*abz)));
ph=get_param([m '/CM31_Live/Split'],'PortHandles');
j=token.watch(strcmp({token.watch.name},'速度误差测试')).column;
assert(strcmp(get_param(ph.Outport(j),'DataLogging'),'on'));
stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
t=(0:9)'/1000;x=zeros(10,27);x(:,2)=stamp.id;x(:,j)=1:10;
for mismatch=0:1
    x(:,2)=stamp.id+mismatch;
    r=Simulink.sdi.createRun('watch_test','vars',timeseries(x,t,'Name','PARAM_FRAME'));
    out=CMFOC_WatchData(Simulink.sdi.getRun(r),b);
    Simulink.sdi.deleteRun(r);
    if mismatch,assert(isempty(out));else
        a=out{find([token.watch.column]==j,1)};
        assert(strcmp(a.Name,'速度误差测试') && isequal(a.Data(:),(1:10)'));
    end
end
CMFOC_Project('normal',m);assert(getSimulinkBlockHandle([m '/CM31_Live'])==-1);
h=get_param([m '/Readback'],'PortHandles');assert(get_param(h.Outport,'Line')~=-1);
CMFOC_Project('external',m);CMFOC_Project('verify',m);
CMFOC_Project('normal',m);
set_param(p.Outport,'DataLogging','off');
save_system(m);CMFOC_Project('native',m);CMFOC_Project('verify',m);
token=jsondecode(fileread(fullfile(b,'schema.json')));
assert(numel(token.watch)==3+4*abz && (getSimulinkBlockHandle([m '/CM31_Live'])~=-1)==abz);
disp('WATCH BUILD PASS')
end
