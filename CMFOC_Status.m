function CMFOC_Status
% 本地检查，不打开 COM、不读取目标板。
root=fileparts(mfilename('fullpath'));
fprintf('Active: %s | Target not queried\n',getappdata(0,'CMFOC31Example'));
for p=["ABZ","SMO"]
    folder=fullfile(root,'Examples',char(p));
    try
        kit=CMFOC_Check(folder,true);
        if kit.noDrive,disp('本机文件为禁止驱动诊断版');else,disp('本机文件为可驱动版');end
        cfg=CMFOC_Config(p);
        fprintf('%s: READY %s (%s)\n',p,cfg.Port,folder);
    catch e
        fprintf('%s: NOT READY | %s\n',p,e.message);
    end
end
end
