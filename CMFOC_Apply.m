function request=CMFOC_Apply
% 当前 SLX 确定算法。仅写算法和速度增益，不发启停或心跳。
m='CM31_M1_XCP';
folder=fileparts(get_param(m,'FileName'));
[~,name]=fileparts(folder);
assert(strcmpi(folder,fullfile(fileparts(mfilename('fullpath')),'Examples',name)));
assert(strcmp(get_param(m,'ExtModeConnected'),'on') && strcmp(get_param(m,'ExtModeTargetSimStatus'),'running'), ...
    '请先在外部模式连接并运行。');
mode=str2double(get_param([m '/Mode'],'Value'));
assert(ismember(mode,[0 1]),'运行中只允许虚拟模式更新速度 PI。');
for key={'Lease','Load A'}
    assert(str2double(get_param([m '/' key{1}],'Value'))==0,'请先停机并清零模式、心跳和负载。');
end
CMFOC_Check(folder,true);
cfg=CMFOC_Config(name);
request=single([1+strcmp(name,'SMO') cfg.Speed.Kp cfg.Speed.Ki]);
block=[m '/Profile'];
if mode==1
    current=sscanf(strrep(get_param(block,'Value'),'[',''),'%f');
    assert(numel(current)==3 && current(1)==request(1),'请先在 Mode 0 应用对应算法。');
end
set_param(block,'Value',mat2str(double(request),17));
fprintf('已请求 %s，核对 M1_FRAME 27:29 = %s。\n',name,mat2str(request));
end
