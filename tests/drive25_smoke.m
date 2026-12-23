function drive25_smoke(src)
if nargin<1,src=fullfile(pwd,'Examples','DualFOC');end
for kind=["AS5600Drive","ABZDrive"]
    d=tempname(fullfile(pwd,'build'));mkdir(d);disp(d)
    m='DriveLab';file=fullfile(d,[m '.slx']);copyfile(fullfile(src,'DualFOC.slx'),file);
    s=fileread(fullfile(src,'PreRUN.m'));
    if kind=="ABZDrive",s=strrep(s,'coupled = false','coupled = true');end
    s=replace(string(s),"cfg.Target = 'Virtual'","cfg.Target = '"+kind+"'");
    if kind=="ABZDrive",s=s+newline+"cfg.Reference=30;cfg.LoadA=0;";end
    writelines([s;"cfg.Continuous=true;"],fullfile(d,'PreRUN.m'));
    cfg=CMFOC_Project('config',d);
    assert(cfg.Drive && cfg.Continuous && cfg.ASDrive==(kind=="AS5600Drive"));
    if cfg.ASDrive
        for k=1:3
            bad=cfg;
            if k==1,bad.Motor.Coupled=true;elseif k==2,bad.Motor.Counts=10000;else,bad.PiPercent=2;end
            blocked=false;try,CMFOC_AxisConfig(bad);catch,blocked=true;end;assert(blocked);
        end
    end
    open_system(file);guard=onCleanup(@()close_system(m,0));
    CMFOC_Project('native',m);CMFOC_Project('verify',m);
    assert(contains(get_param([m '/CM31_Status'],'UserData'),'连续'));
    assert(strcmp(get_param([m '/CM31_Value5'],'AttributesFormatString'),'运行状态'));
    b=fullfile(d,'.cm31',m);
    assert(contains(fileread(fullfile(b,'axis_config.h')),'CM31_CONTINUOUS 1'));
    stamp=jsondecode(fileread(fullfile(b,'stamp.json')));
    assert(~stamp.noDrive && stamp.cfg.NativeDrive);
    CMFOC_Project('normal',m);
    assert(strcmp(get_param([m '/CM31_Status'],'UserData'),'Normal'));
    set_param(m,'SimulationCommand','update');clear guard
    disp(kind+" CONTINUOUS BUILD PASS")
end
end
