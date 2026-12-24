function ok=CMFOC_Download(m)
% 独立工程下载。确认前后都验证同一组工程文件与摘要。
ok=false;
CMFOC_Project('verify',m);
folder=fileparts(get_param(m,'FileName'));
root=fileparts(mfilename('fullpath'));
try
    ocd=CMFOC_OpenOcdRoot(folder);
catch err
    CMFOC_CancelNative(m);
    rethrow(err);
end
b=fullfile(folder,'.cm31',m);
hex=fullfile(b,[m '.hex']);
digest=CMFOC_Hash(hex);
stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
drive=~stamp.noDrive;
if drive
    assert(stamp.native && isfield(stamp.cfg,'NativeDrive') && stamp.cfg.NativeDrive,...
        '旧版试验镜像仅允许通过台架流程烧录。');
    assert(usejava('desktop') && ~batchStartupOptionUsed,'实机驱动需要交互式桌面确认。');
    for k=1:2
        assert(strcmp(get_param(sprintf('%s/M%d_Enable',m,k),'Value'),'0'),'先关闭两路开关。');
    end
    script='flash_abz_drive.ps1';
    mode='限时运行';if stamp.cfg.Continuous,mode='连续运行，需主动停机';end
    target='ABZ';if stamp.cfg.ASDrive,target='AS5600 J5 单轴';end
    msg=sprintf(['覆盖并复位为 %s 可驱动版。%s。开关使能会引起轴系转动。' ...
        '请确认双机停稳、输出关闭、抱闸释放、防护固定、人员远离、24 V、限流符合本次试验设定且可立即断电。\n%s'],target,mode,digest);
else
    script='flash_project.ps1';
    msg=sprintf('覆盖目标并复位，写入禁止驱动版 %s。请确认已停稳、输出已关闭且仅连接一块目标。\n%s',m,digest);
end
% 批处理验收只接受调用者显式指定的一次性禁驱 HEX 摘要。
approved=false;
if ~drive && batchStartupOptionUsed && isappdata(0,'CM31ApprovedDiagnosticSHA256')
    expected=getappdata(0,'CM31ApprovedDiagnosticSHA256');
    rmappdata(0,'CM31ApprovedDiagnosticSHA256');
    assert(strcmp(expected,digest),'待烧录镜像与批准的禁驱 HEX 摘要不同。');
    approved=true;
end
if ~approved && ~strcmp(questdlg(msg,'CMFOC 3.1','烧录','取消','取消'),'烧录'),CMFOC_CancelNative(m);return,end
CMFOC_Project('verify',m);
old=pwd;back=onCleanup(@()cd(old));cd(root);
keys={'CM31_OCD_ROOT','CM31_HEX','CM31_SHA'};
prev=cellfun(@getenv,keys,'UniformOutput',false);
restore=onCleanup(@()restoreEnv(keys,prev));
restoreEnv(keys,{ocd,hex,digest});
status=system(['"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "& ./tools/' script ...
    ' -OpenOcdRoot $env:CM31_OCD_ROOT -Hex $env:CM31_HEX -Expected $env:CM31_SHA"'],'-echo');
assert(status==0,'下载失败。');
if drive,CMFOC_AxisLease(m,'start');end
ok=true;
end

function restoreEnv(keys,values)
for i=1:numel(keys),setenv(keys{i},values{i});end
end
