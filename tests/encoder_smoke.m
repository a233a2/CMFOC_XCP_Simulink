function encoder_smoke(src)
root=pwd;
if nargin<1,src=fullfile(root,'Examples','DualFOC');end
for target=["AS5600Read","ABZRead"]
    d=tempname(fullfile(root,'build'));mkdir(d);
    m='EncoderLab';
    file=fullfile(d,[m '.slx']);copyfile(fullfile(src,'DualFOC.slx'),file);
    writelines([string(fileread(fullfile(src,'PreRUN.m')));"cfg.Target='"+target+"';"],fullfile(d,'PreRUN.m'));
    open_system(file);guard=onCleanup(@()close_system(m,0));
    CMFOC_Project('native',m);CMFOC_Project('verify',m);
    b=fullfile(d,'.cm31',m);
    s=jsondecode(fileread(fullfile(b,'stamp.json')));
    assert(s.noDrive && s.cfg.SensorRead && ~s.cfg.Drive);
    h=fileread(fullfile(b,'cm31_params.h'));
    assert(contains(h,'CM31_ENCODER_OFFSET 16') && contains(h,'CM31_READ_ABZ')==(target=="ABZRead"));
    p=get_param([m '/CM31_Live/Split'],'PortHandles');
    for j=17:20,assert(strcmp(get_param(p.Outport(j),'DataLogging'),'on'));end
    clear guard
    disp(target+" PASS")
end
end
