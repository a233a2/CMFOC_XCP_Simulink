function kit=CMFOC_Check(folder,generated)
% 发布固件校验。代码重建后使用单独的本地凭据。
m='CM31_M1_XCP';
[~,profile]=fileparts(folder);
helpers=fullfile(fileparts(mfilename('fullpath')),'support',profile);
fw=fullfile(fileparts(mfilename('fullpath')),'build','firmware');
local=fullfile(fw,[profile '.json']);
if isfile(local)
    kit=jsondecode(fileread(local));
    cfgFile=fullfile(helpers,'build','config.json');
    assert(strcmp(CMFOC_Hash(cfgFile),kit.config),'生成参数与本地固件不同。请完整构建。');
else
    kit=jsondecode(fileread(fullfile(helpers,'release.json')));
    cfgFile=fullfile(helpers,'defaults.json');
end
library=fullfile(fileparts(mfilename('fullpath')),'CMFOC31_lib.slx');
assert(isfield(kit,'library') && strcmp(CMFOC_Hash(library),kit.library),'库与固件不匹配，请重新构建。');
if bdIsLoaded('CMFOC31_lib')
    assert(strcmpi(get_param('CMFOC31_lib','FileName'),library) && strcmp(get_param('CMFOC31_lib','Dirty'),'off'), ...
        '请关闭其他版本的库或保存库后重新构建。');
end
for key=["elf","hex","slx"]
    f=fullfile(fw,[m '.' char(key)]);
    if key=="slx",f=fullfile(folder,[m '.slx']);end
    assert(isfile(f),'缺少 %s。请使用完整硬件包或运行 fetch.ps1。',f);
    assert(strcmp(CMFOC_Hash(f),kit.(key)),'文件与发布版本不匹配 %s。',f);
end
cfg=CMFOC_Config(profile);
prev=jsondecode(fileread(cfgFile));
assert(isscalar(cfg.Speed.Kp)&&cfg.Speed.Kp>0&&cfg.Speed.Kp<=0.02 && ...
    isscalar(cfg.Speed.Ki)&&cfg.Speed.Ki>0&&cfg.Speed.Ki<=0.5,'速度增益超出允许范围。');
cfg.Speed=rmfield(cfg.Speed,{'Kp','Ki'});
prev.Speed=rmfield(prev.Speed,{'Kp','Ki'});
assert(isequaln(rmfield(cfg,'Port'),rmfield(prev,'Port')), ...
    '参数已变化，不能沿用预编译固件，请完整构建。');
if generated
    p=fullfile(helpers,'build','generated',[m '_ert_rtw']);
    assert(isfile(fullfile(p,'buildInfo.mat')),'请先运行 CMFOC_Install。');
    src=fileread(fullfile(p,[m '.c']));
    for i=0:3
        z=regexp(src,sprintf('Sizes\\.checksums\\[%d\\]\\s*=\\s*\\((\\d+)U\\)',i),'tokens','once');
        assert(~isempty(z)&&str2double(z{1})==kit.checksum(i+1),'模型结构校验失败。');
    end
end
end
