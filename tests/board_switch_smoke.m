function board_switch_smoke
% 同一会话依次进入三类面板。无端口访问，不烧录。
assert(~bdIsLoaded('DualFOC')&&~bdIsLoaded('CM31_M1_XCP'));
root=fileparts(fileparts(mfilename('fullpath')));
for native=[true false true]
    if native
        m='DualFOC';
        open_system(fullfile(root,'Examples',m,[m '.slx']));
        assert(strcmp(get_param([m '/LoadA'],'Value'),'double(single(cfg.LoadA))'));
        assert(strcmp(get_param([m '/LoadA'],'OutDataTypeStr'),'single'));
    else
        m='CM31_M1_XCP';CMFOC_Open('ABZ');
    end
    cleanup=onCleanup(@()close_system(m,0));
    b=target.get('Board','CMFOC31');
    assert(isscalar(b)&&~isempty(b.CommunicationProtocolStacks)==native);
    assert(strcmp(get_param(m,'HardwareBoard'),'CMFOC31'));
    clear cleanup
end
disp('BOARD SWITCH PASS');
end
