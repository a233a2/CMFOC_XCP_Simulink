function CMFOC_AxisLease(m,action)
% 单次下载对应一个定时器。停止、关闭、异常或续期延迟均不自动重启。
name=['CM31Lease_' m];
old=timerfindall('Tag',name);
if ~isempty(old),stop(old);end
if strcmp(action,'stop'),return,end
assert(strcmp(action,'start') && strcmp(get_param(m,'Tag'),'CMFOC31Project'));
folder=fileparts(get_param(m,'FileName'));
[cfg,schema,values]=CMFOC_Project('config',folder);
b=fullfile(folder,'.cm31',m);
stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
assert(stamp.native && ~stamp.noDrive && cfg.NativeDrive && stamp.cfg.NativeDrive);
token=jsondecode(fileread(fullfile(b,'schema.json')));
assert(isequal(values,single(token.initial(:)')) && isequaln(stamp.schema,schema),...
    'PI 初值已变化，请重新构建。');
obj=get_param(m,'Handle');seq=0;started=false;wait=tic;last=tic;
state=struct('initial',values,'values',values,'id',stamp.id,'model',obj,'cfg',cfg,'schema',schema);
t=timer('Tag',name,'ExecutionMode','fixedSpacing','Period',.08,...
    'UserData',state,'TimerFcn',@tick,'StopFcn',@(src,~)delete(src));
start(t);
    function tick(src,~)
        try
            if ~bdIsLoaded(m) || get_param(m,'Handle')~=obj || ~strcmp(get_param(m,'FileName'),fullfile(folder,[m '.slx']))
                stop(src);return
            end
            if ~strcmp(get_param(m,'ExtModeConnected'),'on') || ~strcmp(get_param(m,'ExtModeTargetSimStatus'),'running')
                if started || toc(wait)>45,stop(src);end
                return
            end
            if ~started
                if ~strcmp(get_param([m '/M1_Enable'],'Value'),'0') || ~strcmp(get_param([m '/M2_Enable'],'Value'),'0')
                    error('启动时两路开关必须关闭。');
                end
                started=true;
            elseif toc(last)>.35
                error('主机续期中断，停止会话后重新连接。');
            end
            last=tic;
            seq=mod(seq,65535)+1;
            packetState=src.UserData;
            frame=CMFOC_Packet(schema,packetState.values,stamp.id,seq);
            set_param([m '/Calibration'],'Value',mat2str(double(frame),17));
        catch err
            stop(src);
            warning('CMFOC:Lease','%s',err.message);
        end
    end
end
