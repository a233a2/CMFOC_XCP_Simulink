function trace=tune_smoke(m)
% 只使用已构建的虚拟 FOC 工程。模拟固件接收由 MATLAB 生成的参数包。
root=fileparts(fileparts(mfilename('fullpath')));
folder=fileparts(get_param(m,'FileName'));
b=fullfile(folder,'.cm31',m);d=fullfile(b,'generated','CM31_Task_ert_rtw');
CMFOC_Project('check',m);
stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
[~,schema,v]=CMFOC_Project('config',folder);
assert(isequaln(stamp.schema,schema)&&numel(v)==6);
v=v*single(0.97);
good=CMFOC_Packet(schema,v,stamp.id,1);
wider=schema;wider.Tune_SpeedKp(2)=2;
v(end)=single(1);
bad=CMFOC_Packet(wider,v,stamp.id,2);
blocked=false;
try,CMFOC_Packet(schema,v,stamp.id,2);catch,blocked=true;end
assert(blocked);
clear tune_mex
src=dir(fullfile(d,'*.c'));files=fullfile(d,{src.name});files(strcmp({src.name},'ert_main.c'))=[];
mex('-outdir',b,'-DCM31_PROJECT','-DCM31_NO_DRIVE',['-I' fullfile(root,'tests','mock')],...
    ['-I' fullfile(root,'firmware')],['-I' b],['-I' d],fullfile(root,'tests','tune_mex.c'),...
    fullfile(root,'tests','tune_test.c'),fullfile(root,'firmware','cm31_io.c'),files{:});
addpath(b);rehash;cleanup=onCleanup(@()rmpath(b));
trace=tune_mex(good,bad);clear tune_mex
end
