function id=cm31_parameter_header(b,m,schema,cfg,watch,tunable)
if nargin<5,watch=[];end
% 对照生成代码检查快环变量没有被内联、删除或改名。
keys=fieldnames(schema);n=numel(keys);
dir=fullfile(b,'generated','CM31_Task_ert_rtw');
hdr=fileread(fullfile(dir,'CM31_Task.h'));
if isfield(cfg,'AxisControl') && cfg.AxisControl
    hdr=[hdr newline fileread(fullfile(b,'generated','CM31_Load_ert_rtw','CM31_Load.h'))];
end
names=regexp(hdr,'extern\s+real32_T\s+(Tune_\w+)\s*;','tokens');
found=cellfun(@(x)x{1},names,'UniformOutput',false);
assert(isequal(sort(string(found(:))),sort(string(keys(:)))) || (isempty(found)&&isempty(keys)),...
    '请在 Fast 内引用每个 Tune_* 参数，并保留 single 标量与 ExportedGlobal。声明 %s，实际导出 %s。',strjoin(keys,','),strjoin(found,','));
id=0;
lines={'#pragma once',sprintf('#define CM31_COUNT %d',n)};
if nargin>=4 && isfield(cfg,'Motor') && isfield(cfg.Motor,'Protect') && contains(fileread(fullfile(dir,'CM31_Task.c')),'cm31_m1_sample(')
    CMFOC_CheckM1(cfg);
    lines{end+1}='#define CM31_M1_AS5600 1';
end
if n
    assert(getSimulinkBlockHandle([m '/Calibration'])~=-1 && getSimulinkBlockHandle([m '/Applied'])~=-1,...
        '此旧模型没有具名参数端口，请从新版独立工程模板迁移。');
    token=struct('schema',schema,'slx',CMFOC_Hash(get_param(m,'FileName')));
    if isfield(cfg,'AxisControl') && cfg.AxisControl
        % 即使顶层 XCP 校验字相同，禁驱和可驱动的参数包也不能互认。
        token.axis=rmfield(cfg,'Port');
    end
    if isfield(cfg,'NativeDrive') && cfg.NativeDrive
        token.initial=double(tunable);
        if cfg.PiPercent>0
            assert(all(~cellfun(@isempty,regexp(keys,'^Tune_(SpeedK[pi]|(Current|M2)K[pi][dq])$','once'))),...
                '在线 PI 仅支持 DualFOC 的标准增益。');
            lines{end+1}=sprintf('#define CM31_PI_PERCENT %d',cfg.PiPercent);
        end
    end
    if ~isempty(watch),token.watch=watch;end
    writelines(jsonencode(token),fullfile(b,'schema.json'));
    digest=CMFOC_Hash(fullfile(b,'schema.json'));
    id=1+mod(hex2dec(digest(1:6)),16777215);
    lines{end+1}=sprintf('#define CM31_SCHEMA %dU',id);
    if isfield(cfg,'SensorRead') && cfg.SensorRead
        lines{end+1}=sprintf('#define CM31_ENCODER_OFFSET %d',watch(end-3).column-1);
        if cfg.ABZ,lines{end+1}='#define CM31_READ_ABZ 1';end
    end
    lines{end+1}='#ifdef CM31_DEFINE_SLOTS';
    lines{end+1}='static float *const slots[CM31_COUNT]={';
    for i=1:n,lines{end+1}=['&' keys{i} ','];end
    lines{end+1}='};';
    lines{end+1}='static const float limits[CM31_COUNT][2]={';
    for i=1:n,lines{end+1}=sprintf('{%.9ef,%.9ef},',schema.(keys{i}));end
    lines{end+1}='};';
    if ~isempty(watch)
        lines{end+1}='static inline void cm31_watch(float *v){';
        for j=1:numel(watch)
            w=watch(j);
            if strcmp(w.task,'Encoder'),continue,end
            lines{end+1}=sprintf('v[%d]=%s_Y.%s;',w.column-1,w.task,w.field);
        end
        lines{end+1}='}';
        lines{end+1}='#define CM31_WATCH 1';
    end
    lines{end+1}='#endif';
end
writelines(string(lines),fullfile(b,'cm31_params.h'));
end
