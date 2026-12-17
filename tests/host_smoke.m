function host_smoke
% 从干净的独立 MATLAB 会话运行，离线验证，不碰板子。
m='CM31_M1_XCP';
assert(~bdIsLoaded(m));
for name=["ABZ","SMO","ABZ"]
    CMFOC_Open(name);
    p=fullfile(pwd,'Examples',char(name));
    assert(strcmpi(get_param(m,'FileName'),fullfile(p,[m '.slx'])));
    assert(strcmp(get_param(m,'HardwareBoard'),'CMFOC31'));
    assert(contains(get_param(m,'ExtModeMexArgs'),strrep(fullfile(pwd,'build','firmware'),'\','/')));
    assert(contains(get_param(m,'ExtModeMexArgs'),CMFOC_Port));
    assert(strcmp(get_param(m,'ExtModeConnected'),'off'));
    assert(strcmp(get_param(m,'SimulationStatus'),'stopped'));
    assert(strcmp(get_param([m '/Profile'],'Value'),'[0 0 0]'));
    cfg=CMFOC_Config(name);
    assert(isfield(cfg,'IfDamp')==(name=="SMO"));
    for block=["Mode","Load A","Lease"]
        assert(str2double(get_param([m '/' char(block)],'Value'))==0);
    end
    fprintf('SWITCH PASS %s dirty=%s\n',name,get_param(m,'Dirty'));
end
set_param(m,'Dirty','on');
blocked=false;
try,CMFOC_Open('SMO');catch,blocked=true;end
assert(blocked&&bdIsLoaded(m));
close_system(m,0);
bad=false;
try,CMFOC_Port('COM0');catch,bad=true;end
assert(bad);
CMFOC_Status;
disp('HOST SMOKE PASS');
end
