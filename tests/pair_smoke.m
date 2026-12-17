function pair_smoke
% 在各自目录中分别运行脚本和直接打开 SLX。不会连接目标板。
root=fileparts(fileparts(mfilename('fullpath')));
old=pwd;back=onCleanup(@()cd(old));m='CM31_M1_XCP';
for profile=["ABZ","SMO","ABZ"]
    folder=fullfile(root,'Examples',char(profile));
    cd(folder);clear PreRUN
    PreRUN
    assert(isequaln(evalin('base','FOC'),rmfield(cfg,'Port')));
    assert(isfield(cfg,'SmoGain')==(profile=="SMO"));
    assert(isequaln(cfg,CMFOC_Config(profile)));
    open_system(fullfile(folder,[m '.slx']));
    assert(strcmpi(get_param(m,'FileName'),fullfile(folder,[m '.slx'])));
    assert(contains(get_param(m,'ExtModeMexArgs'),cfg.Port));
    assert(strcmp(get_param(m,'ExtModeConnected'),'off'));
    assert(isequaln(evalin('base','FOC'),rmfield(cfg,'Port')));
    CMFOC_Check(folder,true);
    close_system(m,0);
    fprintf('PAIR PASS %s %s Kp=%g\n',profile,cfg.Port,cfg.Speed.Kp);
end
end
