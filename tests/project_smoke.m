function project_smoke(gcc)
% 从空目录创建双速率模型。只编译与模拟 ADC，绝不打开串口或下载。
root=fileparts(fileparts(mfilename('fullpath')));
addpath(root);
for i=1:2
    m=sprintf('UserLab%d',i);
    folder=tempname(fullfile(root,'build'));
    f=fullfile(folder,[m '.slx']);
    CMFOC_New(f);close_system(m,0);
    script=fullfile(folder,'PreRUN.m');
    if i==2
        s=replace(fileread(script),{'cfg.Axis = 1','cfg.FastHz = 10000'},{'cfg.Axis = 2','cfg.FastHz = 20000'});
        writelines(string(strtrim(s)),script);
    end
    open_system(f);stop=onCleanup(@()close_system(m,0));
    CMFOC_Action('Normal');
    r=sim(m);sig=r.logsout.getElement('SIM_FRAME').Values;
    assert(size(sig.Data,1)==i*10000+1 && sig.Data(end,1)==7);
    CMFOC_Project('build',m,gcc);
    CMFOC_Project('check',m);
    CMFOC_Project('external',m);
    assert(strcmp(get_param(m,'SimulationMode'),'external')&&strcmp(get_param(m,'ExtModeConnected'),'off'));
    CMFOC_Project('normal',m);
    b=fullfile(folder,'.cm31',m);d=fullfile(b,'generated','CM31_Task_ert_rtw');
    clear project_mex
    mex('-outdir',b,'-DCM31_PROJECT','-DCM31_NO_DRIVE',['-I' fullfile(root,'tests','mock')],...
        ['-I' fullfile(root,'firmware')],['-I' b],['-I' d],fullfile(root,'tests','project_mex.c'),fullfile(root,'tests','project_test.c'),...
        fullfile(root,'firmware','cm31_io.c'),fullfile(d,'CM31_Task.c'));
    addpath(b);rehash;project_mex;clear project_mex
    rmpath(b);
    set_param([m '/Gain'],'Value','4');
    r=sim(m);assert(r.logsout.getElement('SIM_FRAME').Values.Data(end,1)==9);
    save_system(m);blocked=false;
    try,CMFOC_Project('check',m);catch e,blocked=contains(e.message,'未匹配');end
    assert(blocked);
    clear stop
end
disp('PROJECT SMOKE PASS');
end
