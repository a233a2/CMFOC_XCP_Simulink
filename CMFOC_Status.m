function CMFOC_Status
% 本地检查，不打开 COM、不读取目标板。
root=fileparts(mfilename('fullpath'));
fprintf('Active: %s | Port: %s | Target not queried\n',getappdata(0,'CMFOC31Example'),CMFOC_Port);
for p=["ABZ","SMO"]
    folder=fullfile(root,'Examples',char(p));
    try
        CMFOC_Check(folder,true);
        fprintf('%s: READY (%s)\n',p,folder);
    catch e
        fprintf('%s: NOT READY | %s\n',p,e.message);
    end
end
end
