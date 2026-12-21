function ok=CMFOC_Download(m)
% 仅供独立诊断工程。确认前后都验证同一组工程文件与摘要。
ok=false;
CMFOC_Project('verify',m);
folder=fileparts(get_param(m,'FileName'));
root=fileparts(mfilename('fullpath'));
ocd=toolFolder('openocd','openocd.exe','选择 OpenOCD 根目录');
if isempty(ocd),CMFOC_CancelNative(m);return,end
b=fullfile(folder,'.cm31',m);
hex=fullfile(b,[m '.hex']);
digest=CMFOC_Hash(hex);
stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
assert(stamp.noDrive,'实机试验镜像仅允许通过台架流程烧录。');
msg=sprintf('覆盖目标并复位，写入禁止驱动版 %s。请确认已停稳、输出已关闭且仅连接一块目标。\n%s',m,digest);
% 批处理验收只接受调用者显式指定的一次性禁驱 HEX 摘要。
approved=false;
if batchStartupOptionUsed && isappdata(0,'CM31ApprovedDiagnosticSHA256')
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
status=system('pwsh -NoProfile -Command "& ./tools/flash_project.ps1 -OpenOcdRoot $env:CM31_OCD_ROOT -Hex $env:CM31_HEX -Expected $env:CM31_SHA"','-echo');
assert(status==0,'下载失败。');
ok=true;
end
function folder=toolFolder(key,exe,title)
folder=getpref('CMFOC31',key,'');
if isempty(folder)||~isfile(fullfile(folder,'bin',exe))
    folder=uigetdir(pwd,title);
    if isequal(folder,0),folder='';return,end
    assert(isfile(fullfile(folder,'bin',exe)),'目录中缺少 bin/%s。',exe);
    setpref('CMFOC31',key,folder);
end
end

function restoreEnv(keys,values)
for i=1:numel(keys),setenv(keys{i},values{i});end
end
