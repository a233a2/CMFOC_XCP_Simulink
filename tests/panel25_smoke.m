function panel25_smoke(src)
d=tempname(fullfile(pwd,'build'));mkdir(d);disp(d)
m='PanelLab';file=fullfile(d,[m '.slx']);copyfile(fullfile(src,'DualFOC.slx'),file);
s=fileread(fullfile(src,'PreRUN.m'));
writelines(replace(string(s),"cfg.Target = 'Virtual'","cfg.Target = 'AS5600Drive'"),fullfile(d,'PreRUN.m'));
open_system(file);guard=onCleanup(@()close_system(m,0));
assert(strcmp(get_param([m '/CM31_Status'],'UserData'),'Normal'));
print(['-s' m],'-dpng','-r85',fullfile(pwd,'build','normal25.png'));
CMFOC_Project('native',m);CMFOC_Project('verify',m);
assert(contains(get_param([m '/CM31_Status'],'UserData'),'限时'));
for k=1:5
    h=get_param(sprintf('%s/CM31_Value%d',m,k),'PortHandles');
    xy=get_param(h.Inport,'Position');srcPort=get_param(get_param(h.Inport,'Line'),'SrcPortHandle');
    xy0=get_param(srcPort,'Position');assert(abs(xy0(2)-xy(2))<=1);
end
b=fullfile(d,'.cm31',m);
assert(contains(fileread(fullfile(b,'axis_config.h')),'CM31_CONTINUOUS 0'));
print(['-s' m],'-dpng','-r85',fullfile(pwd,'build','status25.png'));
CMFOC_Project('normal',m);
assert(strcmp(get_param([m '/CM31_Status'],'UserData'),'Normal'));
CMFOC_Project('external',m);CMFOC_Project('verify',m);
assert(numel(find_system(m,'SearchDepth',1,'Tag','CM31Status25'))==8);
disp('PANEL SHORT BUILD PASS')
end
