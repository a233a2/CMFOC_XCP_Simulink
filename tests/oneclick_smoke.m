function oneclick_smoke(m)
% 在一次性模型副本上运行。无效端口、空 OpenOCD 和自动拒绝的确认框。
cfg=CMFOC_Project('config',fileparts(get_param(m,'FileName')));
assert(strcmp(cfg.Port,'COM999999')&&any(contains(get_param(m,'ExtModeMexArgs'),{'''COM999999''','''COM999998'''})));
assert(strcmp(get_param(m,'HardwareBoard'),'CMFOC31'));
assert(ismember(get_param(m,'SimulationMode'),{'normal','external'})&&strcmp(get_param(m,'ExtModeConnected'),'off'));
folder=tempname;mkdir(folder);mkdir(fullfile(folder,'bin'));
fclose(fopen(fullfile(folder,'bin','openocd.exe'),'w'));
mkdir(fullfile(folder,'openocd','scripts','interface'));
fclose(fopen(fullfile(folder,'openocd','scripts','interface','cmsis-dap.cfg'),'w'));
writelines(["function a=questdlg(msg,varargin)";"a='取消';";...
    "if contains(msg,'写入禁止驱动版'),setappdata(0,'CM31Cancel',msg);end";"end"],fullfile(folder,'questdlg.m'));
original=ispref('CMFOC31','openocd');old=getpref('CMFOC31','openocd','');
setpref('CMFOC31','openocd',folder);addpath(folder,'-begin');rehash;
clean=onCleanup(@()restore(folder,old,original));
assert(strcmpi(which('questdlg'),fullfile(folder,'questdlg.m')));
setappdata(0,'CM31Cancel','');setappdata(0,'CM31Messages',"");
h=coder.internal.toolstripHW.DefaultHardwareBoardHandler('DefaultTarget',get_param(m,'Handle'));
assert(h.isLauncherAvailable()&&h.isSignalLoggingAvailable());
listener=slmsgviewer.registerListener(@(o,e)setappdata(0,'CM31Messages',...
    [getappdata(0,'CM31Messages');string(e.m_MsgObject.Message)]));
stop=onCleanup(@()delete(listener));
h.extModeOneclick([]);
pause(1);
msgs=getappdata(0,'CM31Messages');fprintf('%s\n',msgs(max(1,end-6):end));
assert(contains(getappdata(0,'CM31Cancel'),m),'没有进入下载确认。');
assert(strcmp(get_param(m,'ExtModeConnected'),'off')&&strcmp(get_param(m,'SimulationStatus'),'stopped'));
disp('NATIVE ONECLICK PASS | download cancelled before OpenOCD');
end
function restore(folder,old,original)
if original,setpref('CMFOC31','openocd',old);else,rmpref('CMFOC31','openocd');end
rmpath(folder);clear questdlg
rmappdata(0,'CM31Messages');rmappdata(0,'CM31Cancel');
end
