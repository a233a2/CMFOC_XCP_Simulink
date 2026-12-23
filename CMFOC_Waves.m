function run=CMFOC_Waves(m,profile,show)
% 打开当前模型最近一次记录，不连接硬件，不删除已有仿真。
if nargin<1,m=bdroot;end
if nargin<2,profile=1;end
if nargin<3,show=true;end
names=CMFOC_WaveNames;b='';
if bdIsLoaded(m) && strcmp(get_param(m,'Tag'),'CMFOC31Project')
    cfgFile=fullfile(fileparts(get_param(m,'FileName')),'.cm31',m,'config.json');
    b=fileparts(cfgFile);
    if isfile(cfgFile)
        cfg=jsondecode(fileread(cfgFile));
        if isfield(cfg,'AxisControl') && cfg.AxisControl
            names(11:12)={'控制状态','实测母线电压 (V)'};
        end
    end
end
ids=Simulink.sdi.getAllRunIDs;run=[];
for k=numel(ids):-1:1
    item=Simulink.sdi.getRun(ids(k));
    if strcmp(item.Model,m) && item.SignalCount>0
        run=item;break
    end
end
if isempty(run)
    if show,Simulink.sdi.view;end
    warning('请先打开 M1 滑块，点击运行，再选择曲线。');return
end
run=expandFrame(run,m,names,b);
if profile==5
    sensors=CMFOC_EncoderNames(run);
    if isempty(sensors)
        if show,Simulink.sdi.view;end
        return
    end
    names=sensors;rows={[1 3],[2 4]};
else
    groups={{[1 2]},{[13 3 7]},{[5 6],[1 2]},{4,15}};
    rows=groups{profile};
end
keep={};
for k=1:numel(rows)
    sel=rows{k};available=false(size(sel));
    for i=1:numel(sel),available(i)=~isempty(run.getSignalIDsByName(names{sel(i)}));end
    if any(available),keep{end+1}=sel(available);end %#ok<AGROW>
end
if isempty(keep)
    if show,Simulink.sdi.view;end
    warning('该次记录没有所选波形。请用新版 DualFOC 重新运行，或在检查器中展开原始数据。');return
end
% 只调整这次运行，保留其他工程的记录。
[nr,nc]=Simulink.sdi.getSubPlotLayout;
for k=1:run.SignalCount
    sig=run.getSignalByIndex(k);
    for row=1:nr
        for col=1:nc,sig.plotOnSubPlot(row,col,false);end
    end
end
Simulink.sdi.setSubPlotLayout(numel(keep),1);
colors=[.12 .43 .80;.92 .32 .09;.12 .64 .36];
for k=1:numel(keep)
    for i=1:numel(keep{k})
        sig=run.getSignalsByName(names{keep{k}(i)});sig=sig(1);
        sig.LineColor=colors(i,:);sig.plotOnSubPlot(k,1,true);
    end
end
if show,Simulink.sdi.view;end
end

function out=expandFrame(run,m,names,b)
% 保留外部模式定长帧。只在停止后按需拆成查看用的命名通道，不增加串口上传。
out=run;
if ~isempty(run.getSignalIDsByName(names{1})),return,end
if bdIsLoaded(m) && ~strcmp(get_param(m,'SimulationStatus'),'stopped'),return,end
label=sprintf('%s · 波形 · %d',m,run.ID);
ids=Simulink.sdi.getAllRunIDs;
for k=numel(ids):-1:1
    item=Simulink.sdi.getRun(ids(k));
    if strcmp(item.Name,label),out=item;return,end
end
for type={'SIM_FRAME','BOARD_FRAME'}
    frame=type{1};data=cell(1,12);
    for k=1:run.SignalCount
        s=run.getSignalByIndex(k);
        if strcmp(s.Name,frame)
            v=s.Values;
            if ~isa(v,'timeseries'),continue,end
            a=squeeze(v.Data);
            if size(a,1)~=numel(v.Time),a=a.';end
            if size(a,1)~=numel(v.Time)||size(a,2)<8,continue,end
            for j=1:min(size(a,2),12),data{j}=timeseries(a(:,j),v.Time,'Name',names{j});end
        else
            token=regexp(s.Name,['^' frame '\((\d+)(,1)?\)$'],'tokens','once');
            if isempty(token),continue,end
            j=str2double(token{1});
            if j>=1 && j<=12
                v=s.Values;data{j}=timeseries(v.Data,v.Time,'Name',names{j});
            end
        end
    end
    if ~isempty(data{1})
        data=data(~cellfun(@isempty,data));
        if strcmp(frame,'BOARD_FRAME'),data=[data CMFOC_WatchData(run,b)];end
        id=Simulink.sdi.createRun(label,'vars',data{:});out=Simulink.sdi.getRun(id);
        return
    end
end
end
