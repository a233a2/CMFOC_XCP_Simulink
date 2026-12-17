function tab_smoke
CMFOC_Toolstrip;
m='CM31_M1_XCP';
cfg=jsondecode(fileread('resources/json/cmfoc31Actions.json'));
for key=["ABZ","Normal","External","Check","Library","SMO"]
    for i=1:numel(cfg.entries)
        a=cfg.entries{i};
        if strcmp(a.id,"cm31"+key+"Action")
            evalin('base',a.command);
        end
    end
    switch key
        case {"ABZ","SMO"}
            assert(strcmp(getappdata(0,'CMFOC31Example'),key));
            assert(strcmp(get_param(m,'ExtModeConnected'),'off'));
        case "Normal"
            assert(strcmp(get_param(m,'SimulationMode'),'normal'));
        case "External"
            assert(strcmp(get_param(m,'SimulationMode'),'external'));
            close_system(m,0);
        case "Library"
            assert(bdIsLoaded('CMFOC31_lib'));
    end
end
set_param(m,'Dirty','on');
for action={'Deploy','Build'}
    blocked=false;
    try,CMFOC_Action(action{1});catch e,blocked=contains(e.message,'请先保存');end
    assert(blocked);
end
close_system(m,0);
disp('TAB PASS')
end
